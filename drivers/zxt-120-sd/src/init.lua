-- ZXT-120 SD : Remotec ZXT-120 Z-Wave AC IR extender
local capabilities = require "st.capabilities"
local ZwaveDriver = require "st.zwave.driver"
local defaults = require "st.zwave.defaults"
local cc = require "st.zwave.CommandClass"
local ThermostatMode = (require "st.zwave.CommandClass.ThermostatMode")({ version = 2 })
local ThermostatSetpoint = (require "st.zwave.CommandClass.ThermostatSetpoint")({ version = 1 })
local ThermostatFanMode = (require "st.zwave.CommandClass.ThermostatFanMode")({ version = 1 })
local SensorMultilevel = (require "st.zwave.CommandClass.SensorMultilevel")({ version = 1 })
local Battery = (require "st.zwave.CommandClass.Battery")({ version = 1 })
local Configuration = (require "st.zwave.CommandClass.Configuration")({ version = 1 })
local log = require "log"

local MODES = { "off", "cool", "heat", "dryair", "fanonly" }
local ST_TO_ZW = { off = 0, heat = 1, cool = 2, auto = 3, fanonly = 6, dryair = 8 }
local ZW_TO_ST = { [0] = "off", [1] = "heat", [2] = "cool", [3] = "auto", [6] = "fanonly", [8] = "dryair" }
local SP_HEAT, SP_COOL = 1, 2
local SP_MIN, SP_MAX = 16, 30
local HIDDEN = { visibility = { displayed = false } }

local function emit_supported(device)
  device:emit_event(capabilities.thermostatMode.supportedThermostatModes(MODES, HIDDEN))
  device:emit_event(capabilities.thermostatFanMode.supportedThermostatFanModes({ "auto", "on" }, HIDDEN))
  device:emit_event(capabilities.thermostatCoolingSetpoint.coolingSetpointRange(
    { value = { minimum = SP_MIN, maximum = SP_MAX, step = 1 }, unit = "C" }, HIDDEN))
  device:emit_event(capabilities.thermostatHeatingSetpoint.heatingSetpointRange(
    { value = { minimum = SP_MIN, maximum = SP_MAX, step = 1 }, unit = "C" }, HIDDEN))
end

local function emit_mode(device, m)
  device:emit_event(capabilities.thermostatMode.thermostatMode(m))
  local op = "idle"
  if m == "cool" or m == "dryair" then op = "cooling"
  elseif m == "heat" then op = "heating"
  elseif m == "fanonly" then op = "fan only" end
  device:emit_event(capabilities.thermostatOperatingState.thermostatOperatingState(op))
end

local function do_refresh(device)
  device:send(SensorMultilevel:Get({}))
  device:send(Battery:Get({}))
  device:send(ThermostatMode:Get({}))
  device:send(ThermostatSetpoint:Get({ setpoint_type = SP_COOL }))
  device:send(ThermostatSetpoint:Get({ setpoint_type = SP_HEAT }))
  device:send(ThermostatFanMode:Get({}))
end

local function do_poll(device)
  device:send(SensorMultilevel:Get({}))
  device:send(Battery:Get({}))
end

local function schedule_poll(device)
  local t = device:get_field("poll_timer")
  if t then
    device.thread:cancel_timer(t)
    device:set_field("poll_timer", nil)
  end
  local m = tonumber(device.preferences.pollMinutes) or 60
  if m > 0 then
    local timer = device.thread:call_on_schedule(m * 60, function() do_poll(device) end, "zxt_poll")
    device:set_field("poll_timer", timer)
  end
end

local function set_mode(device, m)
  local zw = ST_TO_ZW[m]
  if zw == nil then
    log.warn("ZXT-120 SD: unsupported mode " .. tostring(m))
    return
  end
  device:send(ThermostatMode:Set({ mode = zw }))
  emit_mode(device, m)
end

local function set_setpoint(device, sp_type, value)
  local v = math.floor((tonumber(value) or 24) + 0.5)
  if v < SP_MIN then v = SP_MIN elseif v > SP_MAX then v = SP_MAX end
  device:send(ThermostatSetpoint:Set({ setpoint_type = sp_type, scale = 0, value = v }))
  if sp_type == SP_COOL then
    device:emit_event(capabilities.thermostatCoolingSetpoint.coolingSetpoint({ value = v, unit = "C" }))
  else
    device:emit_event(capabilities.thermostatHeatingSetpoint.heatingSetpoint({ value = v, unit = "C" }))
  end
end

local function set_fan(device, m)
  local zw = (m == "auto") and 0 or 1
  device:send(ThermostatFanMode:Set({ fan_mode = zw }))
  device:emit_event(capabilities.thermostatFanMode.thermostatFanMode(m == "auto" and "auto" or "on"))
end

-- Z-Wave reports
local function mode_report(driver, device, cmd)
  local m = ZW_TO_ST[cmd.args.mode]
  if m then emit_mode(device, m) end
end

local function supported_report(driver, device, cmd)
  emit_supported(device) -- ignore what the unit says, always use our full list
end

local function setpoint_report(driver, device, cmd)
  local v = cmd.args.value
  if v == nil then return end
  if cmd.args.scale == 1 then v = math.floor(((v - 32) * 5 / 9) + 0.5) end
  if cmd.args.setpoint_type == SP_COOL then
    device:emit_event(capabilities.thermostatCoolingSetpoint.coolingSetpoint({ value = v, unit = "C" }))
  elseif cmd.args.setpoint_type == SP_HEAT then
    device:emit_event(capabilities.thermostatHeatingSetpoint.heatingSetpoint({ value = v, unit = "C" }))
  end
end

local function fan_report(driver, device, cmd)
  local m = (cmd.args.fan_mode == 0) and "auto" or "on"
  device:emit_event(capabilities.thermostatFanMode.thermostatFanMode(m))
end

-- Lifecycle
local function device_init(driver, device)
  emit_supported(device)
  schedule_poll(device)
end

local function device_added(driver, device)
  emit_supported(device)
  if device:get_latest_state("main", capabilities.thermostatMode.ID, "thermostatMode") == nil then
    emit_mode(device, "off")
  end
  do_refresh(device)
end

local function info_changed(driver, device, event, args)
  local old = (args and args.old_st_store and args.old_st_store.preferences) or {}
  local p = device.preferences
  if p.irPower ~= old.irPower then
    local v = (p.irPower == "normal") and 0 or -1 -- -1 = 0xFF high power
    device:send(Configuration:Set({ parameter_number = 28, size = 1, configuration_value = v }))
  end
  if p.acCode ~= old.acCode and (tonumber(p.acCode) or 0) > 0 then
    device:send(Configuration:Set({ parameter_number = 27, size = 2, configuration_value = tonumber(p.acCode) }))
  end
  if p.pollMinutes ~= old.pollMinutes then schedule_poll(device) end
end

local driver_template = {
  supported_capabilities = {
    capabilities.thermostatMode,
    capabilities.thermostatCoolingSetpoint,
    capabilities.thermostatHeatingSetpoint,
    capabilities.thermostatOperatingState,
    capabilities.thermostatFanMode,
    capabilities.temperatureMeasurement,
    capabilities.battery,
    capabilities.refresh,
  },
  capability_handlers = {
    [capabilities.thermostatMode.ID] = {
      [capabilities.thermostatMode.commands.setThermostatMode.NAME] = function(d, dev, cmd) set_mode(dev, cmd.args.mode) end,
      [capabilities.thermostatMode.commands.cool.NAME] = function(d, dev) set_mode(dev, "cool") end,
      [capabilities.thermostatMode.commands.heat.NAME] = function(d, dev) set_mode(dev, "heat") end,
      [capabilities.thermostatMode.commands.auto.NAME] = function(d, dev) set_mode(dev, "auto") end,
      [capabilities.thermostatMode.commands.off.NAME] = function(d, dev) set_mode(dev, "off") end,
    },
    [capabilities.thermostatCoolingSetpoint.ID] = {
      [capabilities.thermostatCoolingSetpoint.commands.setCoolingSetpoint.NAME] = function(d, dev, cmd) set_setpoint(dev, SP_COOL, cmd.args.setpoint) end,
    },
    [capabilities.thermostatHeatingSetpoint.ID] = {
      [capabilities.thermostatHeatingSetpoint.commands.setHeatingSetpoint.NAME] = function(d, dev, cmd) set_setpoint(dev, SP_HEAT, cmd.args.setpoint) end,
    },
    [capabilities.thermostatFanMode.ID] = {
      [capabilities.thermostatFanMode.commands.setThermostatFanMode.NAME] = function(d, dev, cmd) set_fan(dev, cmd.args.mode) end,
      [capabilities.thermostatFanMode.commands.fanAuto.NAME] = function(d, dev) set_fan(dev, "auto") end,
      [capabilities.thermostatFanMode.commands.fanOn.NAME] = function(d, dev) set_fan(dev, "on") end,
    },
    [capabilities.refresh.ID] = {
      [capabilities.refresh.commands.refresh.NAME] = function(d, dev) do_refresh(dev) end,
    },
  },
  zwave_handlers = {
    [cc.THERMOSTAT_MODE] = {
      [ThermostatMode.REPORT] = mode_report,
      [ThermostatMode.SUPPORTED_REPORT] = supported_report,
    },
    [cc.THERMOSTAT_SETPOINT] = { [ThermostatSetpoint.REPORT] = setpoint_report },
    [cc.THERMOSTAT_FAN_MODE] = { [ThermostatFanMode.REPORT] = fan_report },
  },
  lifecycle_handlers = {
    init = device_init,
    added = device_added,
    driverSwitched = device_added,
    doConfigure = device_added,
    infoChanged = info_changed,
  },
}

defaults.register_for_default_handlers(driver_template, driver_template.supported_capabilities)
local driver = ZwaveDriver("zxt-120-sd", driver_template)
require("mesh_report").attach(driver)
driver:run()
