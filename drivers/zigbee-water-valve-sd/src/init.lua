-- Zigbee Water Valve SD - Tuya TS0049 battery water valves (Haozee HZ-WT02, Moes ZWV-YC)
-- Open/close: standard On/Off cluster. Battery: standard Power Configuration cluster.
-- Auto-close time: Tuya private cluster 0xE001, command 0xFE, payload 0x0B + seconds (uint32, big-endian).

local capabilities = require "st.capabilities"
local ZigbeeDriver = require "st.zigbee"
local defaults = require "st.zigbee.defaults"
local battery_defaults = require "st.zigbee.defaults.battery_defaults"
local clusters = require "st.zigbee.zcl.clusters"
local constants = require "st.zigbee.constants"
local data_types = require "st.zigbee.data_types"
local generic_body = require "st.zigbee.generic_body"
local messages = require "st.zigbee.messages"
local zcl_messages = require "st.zigbee.zcl"
local log = require "log"

local OnOff = clusters.OnOff
local PowerConfiguration = clusters.PowerConfiguration
local signal_cap = capabilities["vehiclepatch55148.signalMetrics"]

local timer_cap = capabilities["vehiclepatch55148.valveTimer"]

local TUYA_CLUSTER = 0xE001
local TUYA_CMD_TIMER = 0xFE
local TUYA_DP_IRRIGATION_TIME = 0x0B

local DEFAULT_MINUTES = 10
local BACKUP_GRACE = 60    -- hub closes the valve this many seconds after the valve should have done it
local BACKUP_RETRIES = 10  -- one per minute

local CLOSE_AT = "close_at"        -- persisted, so a hub restart does not lose the backup
local BACKUP_TIMER = "backup_timer"

local function auto_close_minutes(device) -- 0 = no timer
  local minutes = tonumber(device.preferences and device.preferences.autoClose) or DEFAULT_MINUTES
  return math.floor(math.max(0, math.min(1440, minutes)))
end

local function send_auto_close(device)
  local minutes = auto_close_minutes(device)
  local seconds = (minutes == 0 and 1440 or minutes) * 60 -- no timer: 24 h, the most Tuya allows
  local header = zcl_messages.ZclHeader({ cmd = data_types.ZCLCommandId(TUYA_CMD_TIMER) })
  header.frame_ctrl:set_cluster_specific()
  header.frame_ctrl:set_disable_default_response()
  device:send(messages.ZigbeeMessageTx({
    address_header = messages.AddressHeader(
      constants.HUB.ADDR, constants.HUB.ENDPOINT,
      device:get_short_address(), device:get_endpoint(TUYA_CLUSTER),
      constants.HA_PROFILE_ID, TUYA_CLUSTER),
    body = zcl_messages.ZclMessageBody({
      zcl_header = header,
      zcl_body = generic_body.GenericBody(string.pack(">BI4", TUYA_DP_IRRIGATION_TIME, seconds))
    })
  }))
  log.info(string.format("[VALVE] auto-close time sent: %d min", seconds // 60))
end

-- Hub-side backup --------------------------------------------------------------

local function stop_timer(device)
  local timer = device:get_field(BACKUP_TIMER)
  if timer then device.thread:cancel_timer(timer) end
  device:set_field(BACKUP_TIMER, nil)
end

local function cancel_backup(device)
  stop_timer(device)
  if device:get_field(CLOSE_AT) then device:set_field(CLOSE_AT, nil, { persist = true }) end
end

local function schedule_backup(device, delay, attempt)
  stop_timer(device)
  device:set_field(BACKUP_TIMER, device.thread:call_with_delay(delay, function()
    device:set_field(BACKUP_TIMER, nil)
    log.warn(string.format("[VALVE] not reported closed in time, hub sends close (try %d)", attempt))
    device:send(OnOff.server.commands.Off(device))
    device:send(OnOff.attributes.OnOff:read(device))
    if attempt < BACKUP_RETRIES then schedule_backup(device, 60, attempt + 1) end
  end))
end

local function arm_backup(device)
  local minutes = auto_close_minutes(device)
  if minutes == 0 then cancel_backup(device) return end
  local delay = minutes * 60 + BACKUP_GRACE
  device:set_field(CLOSE_AT, os.time() + delay, { persist = true })
  schedule_backup(device, delay, 1)
end

-- Timer text on the tile and device page, refreshed every minute while open ----

local function update_info(device)
  local tick = device:get_field("info_tick")
  if tick then device.thread:cancel_timer(tick) end
  device:set_field("info_tick", nil)
  local close_at = device:get_field(CLOSE_AT)
  local text = device:get_field("is_open") and "\u{221E}" or ""
  if device:get_field("is_open") and close_at then
    local left = math.ceil((close_at - BACKUP_GRACE - os.time()) / 60)
    text = string.format("%dm", math.max(0, left))
    device:set_field("info_tick", device.thread:call_with_delay(60, function() update_info(device) end))
  end
  device:emit_event(timer_cap.timerInfo({ value = text }, { visibility = { displayed = false } }))
end

-- Reports from the valve -------------------------------------------------------

local function emit_signal(device, zb_rx)
  if zb_rx.lqi and zb_rx.rssi then
    device:emit_event(signal_cap.signalMetrics(
      { value = string.format("LQI: %d | RSSI: %d dBm", zb_rx.lqi.value, zb_rx.rssi.value) },
      { visibility = { displayed = false } }))
  end
end

local function on_off_handler(_, device, value, zb_rx)
  if value.value then
    device:emit_event(capabilities.valve.valve.open())
    -- also covers opening with the button on the valve
    if not device:get_field(CLOSE_AT) then arm_backup(device) end
  else
    device:emit_event(capabilities.valve.valve.closed())
    cancel_backup(device)
  end
  device:set_field("is_open", value.value)
  update_info(device)
  emit_signal(device, zb_rx)
end

local function battery_handler(driver, device, value, zb_rx)
  battery_defaults.battery_perc_attr_handler(driver, device, value, zb_rx)
  emit_signal(device, zb_rx)
end

-- Commands ---------------------------------------------------------------------

local function handle_open(_, device)
  send_auto_close(device)
  device:send(OnOff.server.commands.On(device))
  arm_backup(device)
  update_info(device)
end

local function handle_close(_, device)
  device:send(OnOff.server.commands.Off(device))
end

-- Lifecycle --------------------------------------------------------------------

local function device_init(_, device)
  local close_at = device:get_field(CLOSE_AT)
  if close_at then schedule_backup(device, math.max(5, close_at - os.time()), 1) end
  device:set_field("is_open", device:get_latest_state("main", "valve", "valve") == "open")
  update_info(device)
end

local function device_added(_, device)
  device:refresh()
end

local function do_configure(_, device)
  device:configure()
  send_auto_close(device)
end

local function driver_switched(driver, device)
  do_configure(driver, device)
  device:refresh()
  device:try_update_metadata({ profile = "water-valve-battery", provisioning_state = "PROVISIONED" })
end

local function info_changed(_, device, _, args)
  local old = args.old_st_store and args.old_st_store.preferences or {}
  if old.autoClose ~= device.preferences.autoClose then
    send_auto_close(device)
    if device:get_field("is_open") then arm_backup(device) end
  end
  update_info(device)
end

local template = {
  supported_capabilities = { capabilities.valve, capabilities.battery, capabilities.refresh },
  zigbee_handlers = {
    attr = {
      [OnOff.ID] = { [OnOff.attributes.OnOff.ID] = on_off_handler },
      [PowerConfiguration.ID] = {
        [PowerConfiguration.attributes.BatteryPercentageRemaining.ID] = battery_handler
      }
    }
  },
  capability_handlers = {
    [capabilities.valve.ID] = {
      [capabilities.valve.commands.open.NAME] = handle_open,
      [capabilities.valve.commands.close.NAME] = handle_close
    }
  },
  lifecycle_handlers = {
    init = device_init,
    added = device_added,
    doConfigure = do_configure,
    driverSwitched = driver_switched,
    infoChanged = info_changed
  }
}

defaults.register_for_default_handlers(template, template.supported_capabilities)
ZigbeeDriver("zigbee-water-valve-sd", template):run()