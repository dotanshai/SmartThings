local capabilities = require "st.capabilities"
local Driver = require "st.driver"
local cosock = require "cosock"
local socket = cosock.socket
local log = require "log"

local pcStatus = capabilities["perfectworld33337.ps5Status"]
local pcDebug = capabilities["perfectworld33337.ps5Debug"]
local DDP_PORT = 9302
local DDP_MSG = "SRCH * HTTP/1.1\ndevice-discovery-protocol-version:00030010\n"
local DOT = " \194\183 "
local OFF_AFTER = 2 -- failed polls in a row before "off"
local found = {}

local function parse(data, ip)
  local code = tonumber(data:match("^HTTP/%d%.%d%s+(%d+)"))
  if not code then return nil end
  local r = { code = code, ip = ip }
  for k, v in data:gmatch("([%w%-]+):[ \t]*([^\r\n]*)") do r[k:lower()] = v end
  if r["host-type"] ~= "PS5" or not r["host-id"] then return nil end
  r.id = r["host-id"]
  return r
end

local function open_udp(timeout)
  local udp = socket.udp()
  if not udp then return nil end
  udp:setsockname("*", 0)
  udp:settimeout(timeout)
  return udp
end

local function broadcast(wait)
  local results = {}
  local udp = open_udp(0.5)
  if not udp then return results end
  udp:setoption("broadcast", true)
  udp:sendto(DDP_MSG, "255.255.255.255", DDP_PORT)
  local deadline = os.time() + (wait or 3)
  while os.time() < deadline do
    local data, ip = udp:receivefrom()
    local r = data and parse(data, ip)
    if r then
      results[r.id] = r
      found[r.id] = r
    end
  end
  udp:close()
  return results
end

local function query(ip, id)
  local udp = open_udp(1)
  if not udp then return nil, "no socket" end
  local res
  for _ = 1, 3 do
    udp:sendto(DDP_MSG, ip, DDP_PORT)
    local data, from = udp:receivefrom()
    local r = data and parse(data, from)
    if r and r.id == id then res = r; break end
  end
  udp:close()
  if not res then return nil, "no reply" end
  return res
end

local function emit_text(device, key, ev_fn, text, force)
  if force or device:get_field(key) ~= text then
    device:set_field(key, text)
    device:emit_event(ev_fn(text, force and { state_change = true } or nil))
  end
end

local function set_switch(device, want)
  if device:get_latest_state("main", "switch", "switch") ~= want then
    device:emit_event(want == "on" and capabilities.switch.switch.on() or capabilities.switch.switch.off())
    log.info(string.format("[%s] switch -> %s", device.label, want))
  end
end

local function set_debug(device, link, poll_text, force)
  local on = device.preferences.debugMode == true
  emit_text(device, "dbg_link", pcDebug.link, on and link or "Off", on and force)
  emit_text(device, "dbg_poll", pcDebug.poll, on and poll_text or "Off", on and force)
end

local function poll(driver, device, force)
  local id = device.device_network_id
  local ip = device:get_field("ip")
  local res, err
  if ip then res, err = query(ip, id) else err = "no address" end
  if not res then
    local last = device:get_field("last_rediscover") or 0
    if force or os.time() - last > 60 then
      device:set_field("last_rediscover", os.time())
      res = broadcast(2)[id]
      if res and res.ip ~= ip then
        log.info(string.format("[%s] PS5 found at %s", device.label, res.ip))
        device:set_field("ip", res.ip, { persist = true })
        ip = res.ip
      end
    end
  end

  if res then
    device:set_field("fails", 0)
    local text
    if res.code == 200 then
      local app = res["running-app-name"]
      text = (app and app ~= "") and ("On" .. DOT .. app) or "On"
    elseif res.code == 620 then
      text = "Rest mode"
    else
      text = "Unknown (" .. res.code .. ")"
    end
    set_switch(device, res.code == 200 and "on" or "off")
    emit_text(device, "status_text", pcStatus.status, text, force)
    set_debug(device, tostring(ip), "OK" .. DOT .. res.code, force)
    if device.preferences.debugMode == true then
      log.debug(string.format("[%s] poll %s -> %d %s", device.label, tostring(ip), res.code, text))
    end
  else
    local fails = (device:get_field("fails") or 0) + 1
    device:set_field("fails", fails)
    if force or fails >= OFF_AFTER then
      set_switch(device, "off")
      emit_text(device, "status_text", pcStatus.status, "Off", force)
    end
    set_debug(device, tostring(ip), string.format("%s #%d", tostring(err), fails), force)
    if fails <= OFF_AFTER then
      log.warn(string.format("[%s] %s from %s, fail #%d", device.label, tostring(err), tostring(ip), fails))
    end
  end
end

local function start_polling(driver, device)
  local t = device:get_field("timer")
  if t then device.thread:cancel_timer(t) end
  local secs = device.preferences.pollSeconds or 15
  log.info(string.format("[%s] polling every %ss, debug %s", device.label, tostring(secs), tostring(device.preferences.debugMode)))
  device:set_field("timer", device.thread:call_on_schedule(secs, function() poll(driver, device) end, "ps5-poll"))
  device.thread:call_with_delay(1, function() poll(driver, device, true) end)
end

local function device_added(driver, device)
  local f = found[device.device_network_id]
  if f then device:set_field("ip", f.ip, { persist = true }) end
  device:emit_event(capabilities.switch.switch.off())
  device:emit_event(pcStatus.status("Starting..."))
end

local function device_init(driver, device)
  device:online()
  start_polling(driver, device)
end

local function device_removed(driver, device)
  local t = device:get_field("timer")
  if t then device.thread:cancel_timer(t) end
end

local function info_changed(driver, device, event, args)
  local old = args.old_st_store.preferences or {}
  if old.pollSeconds ~= device.preferences.pollSeconds then
    start_polling(driver, device)
  elseif old.debugMode ~= device.preferences.debugMode then
    poll(driver, device, true)
  end
end

-- Read only for now: on/off just re-checks and restores the real state
local function handle_switch(driver, device, cmd)
  local real = device:get_latest_state("main", "switch", "switch") or "off"
  device:emit_event(capabilities.switch.switch(real, { state_change = true }))
  poll(driver, device, true)
end

local function handle_refresh(driver, device, cmd)
  log.info(string.format("[%s] manual refresh", device.label))
  poll(driver, device, true)
end

local function discovery(driver, opts, should_continue)
  local known = {}
  for _, d in ipairs(driver:get_devices()) do known[d.device_network_id] = true end
  log.info("Discovery started")
  while should_continue() do
    for id, ps in pairs(broadcast(3)) do
      if not known[id] then
        known[id] = true
        log.info(string.format("Discovered %s (%s) at %s", tostring(ps["host-name"]), id, ps.ip))
        driver:try_create_device({
          type = "LAN",
          device_network_id = id,
          label = "PS5 Activity Switch SD",
          profile = "ps5",
          manufacturer = "SD",
          model = "PS5",
          vendor_provided_label = "PS5",
        })
      end
    end
  end
  log.info("Discovery ended")
end

local driver = Driver("ps5-sd", {
  discovery = discovery,
  lifecycle_handlers = {
    added = device_added,
    init = device_init,
    removed = device_removed,
    infoChanged = info_changed,
  },
  capability_handlers = {
    [capabilities.switch.ID] = {
      [capabilities.switch.commands.on.NAME] = handle_switch,
      [capabilities.switch.commands.off.NAME] = handle_switch,
    },
    [capabilities.refresh.ID] = {
      [capabilities.refresh.commands.refresh.NAME] = handle_refresh,
    },
  },
})

driver:run()