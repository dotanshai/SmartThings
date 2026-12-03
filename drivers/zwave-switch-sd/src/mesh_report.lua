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
local cc = require "st.zwave.CommandClass"
local Powerlevel = (require "st.zwave.CommandClass.Powerlevel")({ version = 1 })
local PROBE_FRAMES = 6
local PROBE_START_SEC = 90
local PROBE_EVERY_SEC = 24 * 3600
local probe = { queue = {}, cur = nil, res = {}, prepared = false }

function M.prepare(template)
  template.zwave_handlers = template.zwave_handlers or {}
  template.zwave_handlers[cc.POWERLEVEL] = template.zwave_handlers[cc.POWERLEVEL] or {}
  template.zwave_handlers[cc.POWERLEVEL][Powerlevel.TEST_NODE_REPORT] = function(driver, device, cmd)
    M.on_test_report(driver, device, cmd)
  end
  probe.prepared = true
end

local step

local function record(driver, job, status, acks)
  local r = probe.res[job.id] or {}
  probe.res[job.id] = r
  if acks and acks > 0 then r[string.format("%02X", job.t)] = acks end
  if acks and acks > 0 then
    log.info(string.format("[nbr] %s -> %02X: %d/%d", tostring(job.label), job.t, acks, PROBE_FRAMES))
  end
  if job.last then
    local dev = driver:get_device_info(job.id)
    if dev then
      dev:set_field("_nbr", r, { persist = true })
      local n = 0; for _ in pairs(r) do n = n + 1 end
      log.info(string.format("[nbr] %s done: %d neighbors", tostring(job.label), n))
      pcall(M.report, driver, dev)
    end
    probe.res[job.id] = nil
  end
end

local function poll(driver)
  local job = probe.cur
  if not job then return end
  job.tries = job.tries + 1
  if job.tries > 4 then
    record(driver, job, -1, 0)
    probe.cur = nil
    driver:call_with_delay(1, function() step(driver) end)
    return
  end
  local dev = driver:get_device_info(job.id)
  if dev then dev:send(Powerlevel:TestNodeGet({})) end
  job.timer = driver:call_with_delay(3, function() poll(driver) end)
end

step = function(driver)
  local job = table.remove(probe.queue, 1)
  probe.cur = job
  if not job then log.info("[nbr] probe finished"); return end
  local dev = driver:get_device_info(job.id)
  if not dev then probe.cur = nil; return step(driver) end
  job.tries = 0
  dev:send(Powerlevel:TestNodeSet({ test_node_id = job.t, power_level = 0, test_frame_count = PROBE_FRAMES }))
  job.timer = driver:call_with_delay(4, function() poll(driver) end)
end

function M.on_test_report(driver, device, cmd)
  local job = probe.cur
  if not job or job.id ~= device.id then return end
  local st = cmd.args.status_of_operation
  if st == 2 then return end -- still in progress; poll() asks again
  if job.timer then driver:cancel_timer(job.timer) end
  record(driver, job, st, cmd.args.test_frame_count or 0)
  probe.cur = nil
  driver:call_with_delay(1, function() step(driver) end)
end

local function start_probe(driver)
  if probe.cur or #probe.queue > 0 then return end
  local devs, maxn = {}, 0x20
  for _, dev in ipairs(driver:get_devices()) do
    if dev.network_type == require("st.device").NETWORK_TYPE_ZWAVE and dev.device_network_id then
      local n = tonumber(dev.device_network_id, 16)
      if n then devs[#devs + 1] = { dev = dev, n = n }; if n + 8 > maxn then maxn = n + 8 end end
    end
  end
  if maxn > 232 then maxn = 232 end
  for _, d in ipairs(devs) do
    local targets = {}
    for t = 1, maxn do if t ~= d.n then targets[#targets + 1] = t end end
    for i, t in ipairs(targets) do
      probe.queue[#probe.queue + 1] = { id = d.dev.id, label = d.dev.label, t = t, last = (i == #targets) }
    end
  end
  log.info(string.format("[nbr] probe start: %d devices, node ids 01-%02X, %d tests", #devs, maxn, #probe.queue))
  step(driver)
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
