local capabilities = require "st.capabilities"
local Driver = require "st.driver"
local cosock = require "cosock"
local socket = cosock.socket
local json = require "dkjson"
local log = require "log"

local pcStatus = capabilities["perfectworld33337.pcStatus"]
local DISC_PORT = 47811
local DISC_MSG = "PCACTIVITY_DISCOVER"
local found = {}

local function broadcast(wait)
  local results = {}
  local udp = socket.udp()
  if not udp then return results end
  udp:setsockname("*", 0)
  udp:setoption("broadcast", true)
  udp:settimeout(0.5)
  udp:sendto(DISC_MSG, "255.255.255.255", DISC_PORT)
  local deadline = os.time() + (wait or 3)
  while os.time() < deadline do
    local data, ip = udp:receivefrom()
    if data then
      local obj = json.decode(data)
      if type(obj) == "table" and obj.id then
        obj.ip = ip
        results[obj.id] = obj
        found[obj.id] = obj
      end
    end
  end
  udp:close()
  return results
end

local function query(ip, port)
  local tcp = socket.tcp()
  tcp:settimeout(3)
  local ok, err = tcp:connect(ip, port)
  if not ok then tcp:close(); return nil, err end
  tcp:send("GET /idle HTTP/1.0\r\nHost: " .. ip .. "\r\n\r\n")
  local chunks = {}
  while true do
    local data, _, partial = tcp:receive(1024)
    local piece = data or partial
    if piece and #piece > 0 then table.insert(chunks, piece) end
    if not data then break end
  end
  tcp:close()
  local body = table.concat(chunks):match("\r\n\r\n(.*)$")
  if not body then return nil, "bad response" end
  local obj = json.decode(body)
  if type(obj) ~= "table" then return nil, "bad json" end
  return obj
end

local function set_switch(device, want)
  if device:get_latest_state("main", "switch", "switch") ~= want then
    device:emit_event(want == "on" and capabilities.switch.switch.on() or capabilities.switch.switch.off())
    log.info(string.format("[%s] switch -> %s", device.label, want))
  end
end

local function set_status(device, text, force)
  if force or device:get_field("status_text") ~= text then
    device:set_field("status_text", text)
    device:emit_event(pcStatus.status(text, force and { state_change = true } or nil))
  end
end

local function poll(driver, device, force)
  local ip, port = device:get_field("ip"), device:get_field("port")
  local res, err
  if ip and port then res, err = query(ip, port) end
  if not res then
    local last = device:get_field("last_rediscover") or 0
    if force or os.time() - last > 60 then
      device:set_field("last_rediscover", os.time())
      local r = broadcast(2)[device.device_network_id]
      if r then
        device:set_field("ip", r.ip, { persist = true })
        device:set_field("port", r.port, { persist = true })
        ip, port = r.ip, r.port
        log.info(string.format("[%s] PC found at %s:%s", device.label, r.ip, tostring(r.port)))
        res, err = query(r.ip, r.port)
      end
    end
  end
  if res and res.idle then
    if (device:get_field("fails") or 0) > 0 then log.info(string.format("[%s] PC reachable again", device.label)) end
    device:set_field("fails", 0)
    local limit = (device.preferences.idleMinutes or 10) * 60
    local want = (res.idle < limit) and "on" or "off"
    log.debug(string.format("[%s] poll %s:%s idle=%ss limit=%ss pid=%s -> %s", device.label, tostring(ip), tostring(port), tostring(res.idle), tostring(limit), tostring(res.pid), want))
    if device:get_field("last_want") ~= want then device:set_field("since", string.sub(tostring(res.now or ""), 1, 5)); device:set_field("last_want", want) end
    set_switch(device, want)
    local text
    if want == "on" then
      text = string.format("Active since %s · PID %s", tostring(device:get_field("since")), tostring(res.pid))
    else
      text = string.format("Idle since %s · PID %s", tostring(res.lastInput or "?"), tostring(res.pid))
    end
    if force then text = text .. string.format(" · %s", tostring(res.now or "")) end
    set_status(device, text, force)
  else
    device:set_field("last_want", nil)
    local fails = (device:get_field("fails") or 0) + 1
    device:set_field("fails", fails)
    log.warn(string.format("[%s] PC not reachable (%s:%s, %s), fail #%d", device.label, tostring(ip), tostring(port), tostring(err), fails))
    set_switch(device, "off")
    set_status(device, "PC off / asleep / agent stopped", force)
  end
end

local function start_polling(driver, device)
  local t = device:get_field("timer")
  if t then device.thread:cancel_timer(t) end
  local secs = device.preferences.pollSeconds or 15
  log.info(string.format("[%s] polling every %ss, idle limit %s min", device.label, tostring(secs), tostring(device.preferences.idleMinutes)))
  device:set_field("timer", device.thread:call_on_schedule(secs, function() poll(driver, device) end, "pc-poll"))
  device.thread:call_with_delay(1, function() poll(driver, device, true) end)
end

local function device_added(driver, device)
  local f = found[device.device_network_id]
  if f then
    device:set_field("ip", f.ip, { persist = true })
    device:set_field("port", f.port, { persist = true })
  end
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
  else
    poll(driver, device, true)
  end
end

local function handle_refresh(driver, device, cmd)
  log.info(string.format("[%s] manual refresh", device.label))
  poll(driver, device, true)
end

local function discovery(driver, opts, should_continue)
  local known, created = {}, {}
  for _, d in ipairs(driver:get_devices()) do known[d.device_network_id] = true end
  log.info("Discovery started")
  while should_continue() do
    for id, pc in pairs(broadcast(3)) do
      if not known[id] and not created[id] then
        created[id] = true
        log.info(string.format("Discovered PC %s (%s) at %s", tostring(pc.name), id, pc.ip))
        driver:try_create_device({
          type = "LAN",
          device_network_id = id,
          label = "PC Active - " .. tostring(pc.name or "PC"),
          profile = "pc-activity",
          manufacturer = "SD",
          model = "PC Activity",
          vendor_provided_label = "PC Activity",
        })
      elseif known[id] then
        log.debug(string.format("PC %s already added - skipped", tostring(pc.name)))
      end
    end
  end
  log.info("Discovery ended")
end

local driver = Driver("pc-activity-sd", {
  discovery = discovery,
  lifecycle_handlers = {
    added = device_added,
    init = device_init,
    removed = device_removed,
    infoChanged = info_changed,
  },
  capability_handlers = {
    [capabilities.switch.ID] = {
      [capabilities.switch.commands.on.NAME] = handle_refresh,
      [capabilities.switch.commands.off.NAME] = handle_refresh,
    },
    [capabilities.refresh.ID] = {
      [capabilities.refresh.commands.refresh.NAME] = handle_refresh,
    },
  },
})

driver:run()