local Driver = require "st.driver"
local capabilities = require "st.capabilities"
local cosock = require "cosock"
local socket = cosock.socket
local log = require "log"

local NUM = 10
local VALUES = { "pushed" }
local bandUrl = capabilities["perfectworld33337.bandurl"]

local function comp_id(b)
  if b == 1 then return "main" end
  return "button" .. b
end

local function hub_ip(driver)
  local env = driver.environment_info
  return (env and env.hub_ipv4) or "HUB-IP"
end

local function publish_url(driver)
  if not driver.server_port then return end
  local url = "http://" .. hub_ip(driver) .. ":" .. driver.server_port .. "/press?b="
  log.info("Band Buttons URL: " .. url .. "1")
  for _, device in ipairs(driver:get_devices()) do
    device:emit_event(bandUrl.url({ value = url }))
  end
end

local function parse_query(q)
  local t = {}
  for k, v in string.gmatch(q or "", "([^&=]+)=([^&]*)") do t[k] = v end
  return t
end

local function respond(client, code, text)
  local status = (code == 200) and "200 OK" or (code == 403 and "403 Forbidden" or "400 Bad Request")
  client:send("HTTP/1.1 " .. status .. "\r\nContent-Type: text/plain\r\nContent-Length: "
    .. #text .. "\r\nConnection: close\r\n\r\n" .. text)
end

local function press(driver, q)
  local device = driver:get_devices()[1]
  if not device then return 400, "no device" end
  local key = device.preferences and device.preferences.secretKey
  if key and key ~= "" and q.k ~= key then return 403, "bad key" end
  local b = tonumber(q.b or "")
  if not b or b < 1 or b > NUM then return 400, "b must be 1-" .. NUM end
  device:emit_component_event(device.profile.components[comp_id(b)],
    capabilities.button.button.pushed({ state_change = true }))
  log.info(string.format("Band Buttons: button%d pushed", b))
  return 200, "OK button" .. b .. " pushed"
end

local function handle_client(driver, client)
  client:settimeout(5)
  local line = client:receive("*l")
  if not line then client:close() return end
  repeat local h = client:receive("*l") until not h or h == ""
  local target = line:match("^%u+%s+(%S+)") or "/"
  local path, q = target:match("^([^?]*)%??(.*)$")
  if path == "/press" then
    local code, text = press(driver, parse_query(q))
    respond(client, code, text)
  else
    respond(client, 200, "Band Buttons SD OK - use /press?b=1")
  end
  client:close()
end

local function start_server(driver)
  local server = socket.tcp()
  server:bind("0.0.0.0", 0)
  server:listen(10)
  local _, port = server:getsockname()
  driver.server_port = port
  log.info("Band Buttons SD listening on port " .. tostring(port))
  publish_url(driver)
  driver:call_with_delay(5, function() publish_url(driver) end)
  while true do
    local client = server:accept()
    if client then
      cosock.spawn(function() handle_client(driver, client) end, "client")
    end
  end
end

local function device_init(driver, device)
  local hide = { visibility = { displayed = false } }
  for i = 1, NUM do
    local c = device.profile.components[comp_id(i)]
    if c then
      device:emit_component_event(c, capabilities.button.numberOfButtons({ value = 1 }, hide))
      device:emit_component_event(c, capabilities.button.supportedButtonValues(VALUES, hide))
    end
  end
  publish_url(driver)
end

local function discovery(driver, opts, should_continue)
  if #driver:get_devices() == 0 then
    driver:try_create_device({
      type = "LAN",
      device_network_id = "band-buttons-sd-1",
      label = "Band Buttons",
      profile = "band-buttons",
      manufacturer = "SD",
      model = "band-buttons",
      vendor_provided_label = "Band Buttons",
    })
  end
end

local driver = Driver("band-buttons-sd", {
  discovery = discovery,
  lifecycle_handlers = { init = device_init, added = device_init, infoChanged = device_init },
})

cosock.spawn(function() start_server(driver) end, "http-server")
driver:run()