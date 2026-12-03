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
  local value = json.encode({
    node = hex(device.device_network_id), hub = hex(hub), route = route, hops = #route,
    tx = m.totalTransmittedMessages, rx = m.totalReceivedMessages, fail = m.transmitFailures, ts = os.time(),
    upd = mesh.updatedTime,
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
end

return M
