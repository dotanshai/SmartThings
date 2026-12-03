-- mesh_report.lua - Shai D. SD drivers
-- Publishes the hub's stored Z-Wave route (hub <- repeaters <- device) to perfectworld33337.zwaveMesh
local capabilities = require "st.capabilities"
local json = require "st.json"
local log = require "log"

local CAP_ID = "perfectworld33337.zwaveMesh"
local SWEEP_SEC = 120
local FORCE_SEC = 1800
local M = {}
local first_sweep = true

local function hex(v)
  if type(v) == "number" then return string.format("%02X", v) end
  return tostring(v)
end

local function diag(device, msg)
  if device:get_field("_mesh_diag") ~= msg then device:set_field("_mesh_diag", msg); log.info(string.format("[mesh] %s: %s", tostring(device.label or device.id), msg)) end
end

local function build(driver, device)
  local data = (device.st_store or {}).data
  if type(data) ~= "table" then diag(device, "st_store.data is " .. type(data)); return nil end
  local keys = {}
  for k, _ in pairs(data) do keys[#keys + 1] = tostring(k) end
  local mesh = data.meshInfo
  if mesh == nil then diag(device, "no meshInfo | data keys: " .. table.concat(keys, ",")); return nil end
  if type(mesh) == "string" then
    local ok, t = pcall(json.decode, mesh)
    if not ok or type(t) ~= "table" then diag(device, "meshInfo not JSON: " .. mesh:sub(1, 200)); return nil end
    mesh = t
  end
  local route = setmetatable({}, { __jsontype = "array" })
  for _, node in ipairs(mesh.route or {}) do route[#route + 1] = hex(node.deviceId) end
  local m = mesh.metrics or {}
  local hub = (driver.environment_info and driver.environment_info.hub_zwave_id) or 1
  local key = table.concat(route, ">") .. "|" .. tostring(mesh.updatedTime)
  local nb = device:get_field("_nbr")
  if type(nb) == "table" then
    local ks = {}
    for k, v in pairs(nb) do ks[#ks + 1] = k .. ":" .. tostring(v) end
    table.sort(ks); key = key .. "|" .. table.concat(ks, ",")
  end
  local value = json.encode({
    node = hex(device.device_network_id), hub = hex(hub), route = route, hops = #route,
    tx = m.totalTransmittedMessages, rx = m.totalReceivedMessages, fail = m.transmitFailures, ts = os.time(),
    upd = mesh.updatedTime,
    nbr = device:get_field("_nbr"),
  })
  return value, key
end

function M.report(driver, device)
  if device.network_type ~= require("st.device").NETWORK_TYPE_ZWAVE then return end
  if device.device_network_id == nil then diag(device, "no network id"); return end
  if not device:supports_capability_by_id(CAP_ID) then diag(device, "capability not in profile"); return end
  local value, key = build(driver, device)
  if value == nil then return end
  local now = os.time()
  if device:get_field("_mesh_key") == key and (now - (device:get_field("_mesh_ts") or 0)) < FORCE_SEC then return end
  device:emit_event(capabilities[CAP_ID].mesh({ value = value }, { visibility = { displayed = false } }))
  device:set_field("_mesh_key", key)
  device:set_field("_mesh_ts", now)
  log.info(string.format("[mesh] %s route %s", tostring(device.label or device.id), key))
end


-- ---------- Neighbor probe (Powerlevel Test Node) ----------
-- Each device sends test frames DIRECTLY (no routing) to every node id and reports
-- how many were acknowledged: a real, current neighbor list measured by the device.
-- Per device we first calibrate the security encapsulation against the hub (node 01).
local zw = require "st.zwave"
local cc = require "st.zwave.CommandClass"
local Powerlevel = (require "st.zwave.CommandClass.Powerlevel")({ version = 1 })
local PROBE_FRAMES = 6
local PROBE_START_SEC = 90
local PROBE_EVERY_SEC = 24 * 3600
local MODES = { { "AUTO", zw.ENCAP.AUTO }, { "S0", zw.ENCAP.S0 }, { "NONE", zw.ENCAP.NONE }, { "S2_UNAUTH", zw.ENCAP.S2_UNAUTH }, { "S2_AUTH", zw.ENCAP.S2_AUTH } }
local probe = { prepared = false, running = false }

function M.prepare(template)
  template.zwave_handlers = template.zwave_handlers or {}
  template.zwave_handlers[cc.POWERLEVEL] = template.zwave_handlers[cc.POWERLEVEL] or {}
  template.zwave_handlers[cc.POWERLEVEL][Powerlevel.TEST_NODE_REPORT] = function(driver, device, cmd)
    M.on_test_report(driver, device, cmd)
  end
  probe.prepared = true
end

local next_test

local function cur_dev(driver)
  local d = probe.devs and probe.devs[probe.di]
  return d and driver:get_device_info(d.id), d
end

local function send(dev, cmd_ctor, args)
  local m = MODES[probe.mode or 1]
  dev:send(cmd_ctor(Powerlevel, args, { encap = m[2] }))
end

local function finish_device(driver, ok)
  local dev, d = cur_dev(driver)
  if dev and ok then
    dev:set_field("_nbr", probe.res, { persist = true })
    dev:set_field("_nbr_mode", probe.mode, { persist = true })
    local n = 0; for _ in pairs(probe.res) do n = n + 1 end
    log.info(string.format("[nbr] %s done: %d neighbors (mode %s)", tostring(d.label), n, MODES[probe.mode][1]))
    pcall(M.report, driver, dev)
  elseif d then
    log.warn(string.format("[nbr] %s: no Powerlevel reply in any security mode - skipped", tostring(d.label)))
  end
  probe.di = probe.di + 1
  probe.ti, probe.res, probe.calibrated = 0, {}, false
  local nd = probe.devs[probe.di]
  probe.mode = nd and (driver:get_device_info(nd.id) and driver:get_device_info(nd.id):get_field("_nbr_mode")) or 1
  driver:call_with_delay(1, function() next_test(driver) end)
end

-- result of one test: acks = number acknowledged, or nil on timeout
local function result(driver, acks)
  probe.waiting = false
  local d = probe.devs[probe.di]
  if not probe.calibrated then
    if acks ~= nil then
      probe.calibrated = true
      log.info(string.format("[nbr] %s answers in mode %s (hub %d/%d)", tostring(d.label), MODES[probe.mode][1], acks, PROBE_FRAMES))
      if acks > 0 then probe.res["01"] = acks end
    elseif probe.mode < #MODES then
      probe.mode = probe.mode + 1
    else
      return finish_device(driver, false)
    end
  else
    local t = probe.targets[probe.ti]
    if acks and acks > 0 then
      probe.res[string.format("%02X", t)] = acks
      log.info(string.format("[nbr] %s -> %02X: %d/%d", tostring(d.label), t, acks, PROBE_FRAMES))
    end
  end
  driver:call_with_delay(1, function() next_test(driver) end)
end

local function poll(driver, tries)
  if not probe.waiting then return end
  if tries > 3 then return result(driver, nil) end
  local dev = cur_dev(driver)
  if dev then send(dev, Powerlevel.TestNodeGet, {}) end
  probe.timer = driver:call_with_delay(2, function() poll(driver, tries + 1) end)
end

next_test = function(driver)
  local dev, d = cur_dev(driver)
  if not d then probe.running = false; log.info("[nbr] probe finished"); return end
  if not dev then return finish_device(driver, false) end
  local t
  if not probe.calibrated then
    t = 1
  else
    probe.ti = probe.ti + 1
    t = probe.targets[probe.ti]
    if t == d.n then probe.ti = probe.ti + 1; t = probe.targets[probe.ti] end
    if not t then return finish_device(driver, true) end
    if t == 1 then return next_test(driver) end -- hub already measured during calibration
  end
  probe.waiting = true
  send(dev, Powerlevel.TestNodeSet, { test_node_id = t, power_level = 0, test_frame_count = PROBE_FRAMES })
  probe.timer = driver:call_with_delay(3, function() poll(driver, 1) end)
end

function M.on_test_report(driver, device, cmd)
  local d = probe.devs and probe.devs[probe.di]
  if not probe.waiting or not d or d.id ~= device.id then return end
  if cmd.args.status_of_operation == 2 then return end -- in progress; poll asks again
  if probe.timer then driver:cancel_timer(probe.timer) end
  result(driver, cmd.args.test_frame_count or 0)
end

local function start_probe(driver)
  if probe.running then return end
  local devs, maxn = {}, 0x20
  local function seen(n) if n and n + 0x14 > maxn then maxn = n + 0x14 end end
  for _, dev in ipairs(driver:get_devices()) do
    if dev.network_type == require("st.device").NETWORK_TYPE_ZWAVE and dev.device_network_id then
      local n = tonumber(dev.device_network_id, 16)
      if n then
        devs[#devs + 1] = { id = dev.id, label = dev.label, n = n }; seen(n)
        local data = (dev.st_store or {}).data or {}
        local mi = data.meshInfo
        if type(mi) == "string" then local ok, t = pcall(json.decode, mi); mi = ok and t or nil end
        if type(mi) == "table" then for _, r in ipairs(mi.route or {}) do seen(tonumber(tostring(r.deviceId), 16)) end end
      end
    end
  end
  if maxn > 232 then maxn = 232 end
  probe.targets = {}
  for t = 1, maxn do probe.targets[#probe.targets + 1] = t end
  probe.devs, probe.di, probe.ti, probe.res, probe.calibrated, probe.running = devs, 1, 0, {}, false, true
  probe.mode = (devs[1] and driver:get_device_info(devs[1].id) and driver:get_device_info(devs[1].id):get_field("_nbr_mode")) or 1
  log.info(string.format("[nbr] probe start: %d devices, node ids 01-%02X", #devs, maxn))
  next_test(driver)
end

function M.attach(driver)
  local function sweep()
    local devs = driver:get_devices()
    log.info("[mesh] sweep: " .. #devs .. " devices")
    for _, dev in ipairs(devs) do
      local ok, err = pcall(M.report, driver, dev)
      if not ok then log.warn("[mesh] error: " .. tostring(err)) end
    end
    first_sweep = false
  end
  log.info("[mesh] attached")
  driver:call_with_delay(20, sweep)
  driver:call_on_schedule(SWEEP_SEC, sweep, "zwave_mesh_sweep")
  if probe.prepared then
    driver:call_with_delay(PROBE_START_SEC, function() start_probe(driver) end)
    driver:call_on_schedule(PROBE_EVERY_SEC, function() start_probe(driver) end, "zwave_nbr_probe")
  end
end

return M
