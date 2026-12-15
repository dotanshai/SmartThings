local capabilities = require "st.capabilities"
local Driver = require "st.driver"
local cosock = require "cosock"
local socket = cosock.socket
local json = require "dkjson"
local log = require "log"

local pcStatus = capabilities["perfectworld33337.pcStatus"]
local pcDebug = capabilities["perfectworld33337.pcDebug"]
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

local function update_tz(device, now_str)
  local h, m, s = tostring(now_str or ""):match("^(%d+):(%d+):(%d+)$")
  if not h then return end
  local pcs = tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)
  local d = (pcs - (os.time() % 86400)) % 86400
  if d > 43200 then d = d - 86400 end
  device:set_field("tzoff", math.floor(d / 900 + 0.5) * 900)
end

local function clock(device)
  return os.date("!%H:%M:%S", os.time() + (device:get_field("tzoff") or 0))
end

local function debug_on(device)
  return device.preferences.debugMode == true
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
  if debug_on(device) then
    emit_text(device, "dbg_link", pcDebug.link, link, force)
    emit_text(device, "dbg_poll", pcDebug.poll, poll_text, force)
  else
    emit_text(device, "dbg_link", pcDebug.link, "Off - enable in Settings", false)
    emit_text(device, "dbg_poll", pcDebug.poll, "Off - enable in Settings", false)
  end
end

local function poll(driver, device, force)
  local ip, port = device:get_field("ip"), device:get_field("port")
  local res, err
  local udp_seen = false
  if ip and port then res, err = query(ip, port) else err = "no address yet" end
  if not res then
    local last = device:get_field("last_rediscover") or 0
    if force or os.time() - last > 60 then
      device:set_field("last_rediscover", os.time())
      local r = broadcast(2)[device.device_network_id]
      if r then
        udp_seen = true
        if r.ip ~= ip or r.port ~= port then
          log.info(string.format("[%s] PC found at %s:%s", device.label, r.ip, tostring(r.port)))
        end
        device:set_field("ip", r.ip, { persist = true })
        device:set_field("port", r.port, { persist = true })
        ip, port = r.ip, r.port
        res, err = query(r.ip, r.port)
      end
    end
  end
  local limit = (device.preferences.idleMinutes or 10) * 60
  if res and res.idle then
    if (device:get_field("fails") or 0) > 0 then log.info(string.format("[%s] PC reachable again", device.label)) end
    device:set_field("fails", 0)
    update_tz(device, res.now)
    local want = (res.idle < limit) and "on" or "off"
    if device:get_field("last_want") ~= want then
      device:set_field("since", string.sub(tostring(res.now or ""), 1, 5))
      device:set_field("last_want", want)
    end
    set_switch(device, want)
    local text
    if want == "on" then
      text = string.format("Active since %s · PID %s", tostring(device:get_field("since")), tostring(res.pid))
    else
      text = string.format("Idle since %s · PID %s", tostring(res.lastInput or "?"), tostring(res.pid))
    end
    if force then text = text .. string.format(" · %s", tostring(res.now or "")) end
    emit_text(device, "status_text", pcStatus.status, text, force)
    if debug_on(device) then
      log.debug(string.format("[%s] poll %s:%s idle=%ss limit=%ss pid=%s ver=%s -> %s", device.label, tostring(ip), tostring(port), tostring(res.idle), tostring(limit), tostring(res.pid), tostring(res.ver), want))
    end
    set_debug(device,
      string.format("%s:%s · v%s", tostring(ip), tostring(port), tostring(res.ver or "?")),
      string.format("%s · idle %s/%ss · ok", clock(device), tostring(res.idle), tostring(limit)), force)
  else
    device:set_field("last_want", nil)
    local fails = (device:get_field("fails") or 0) + 1
    device:set_field("fails", fails)
    local e = tostring(err or "no reply")
    local text
    if udp_seen then
      text = "Blocked - check firewall/antivirus"
    elseif e:find("refused") then
      text = "Agent stopped (PC is on)"
    else
      text = "PC off / asleep"
    end
    log.warn(string.format("[%s] PC not reachable (%s:%s, %s, udp=%s), fail #%d", device.label, tostring(ip), tostring(port), e, tostring(udp_seen), fails))
    set_switch(device, "off")
    emit_text(device, "status_text", pcStatus.status, text, force)
    set_debug(device,
      string.format("%s:%s", tostring(ip), tostring(port)),
      string.format("%s · %s · fail %d", clock(device), e, fails), force)
  end
end

local function start_polling(driver, device)
  local t = device:get_field("timer")
  if t then device.thread:cancel_timer(t) end
  local secs = device.preferences.pollSeconds or 15
  log.info(string.format("[%s] polling every %ss, idle limit %s min, debug %s", device.label, tostring(secs), tostring(device.preferences.idleMinutes), tostring(device.preferences.debugMode)))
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