# SmartThings Integrations by Shai D.

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/dotan_shai)

Free SmartThings integrations for the Israeli and global SmartThings community.

### 🆕 New: [Matter RVC SD - robot vacuums](drivers/matter-rvc-sd)
For Matter robot vacuums (tested on Ecovacs T50). Go Home now ends the cleaning job, so the robot docks as Charging instead of Paused - room selection and the next Start work again. Switch from the stock driver without re-pairing.

### 🆕 New: [Matter RVC SD - robot vacuums](drivers/matter-rvc-sd)
For Matter robot vacuums (tested on Ecovacs T50). Go Home now ends the cleaning job, so the robot docks as Charging instead of Paused - room selection and the next Start work again. Switch from the stock driver without re-pairing.

### 🆕 New: [PalGate – open gates from SmartThings](schemas/palgate)
Open PalGate gates from the SmartThings app, by voice (Alexa / Google / Bixby) or from Routines, with a "last result" tile showing if the gate opened. Needs remote-open permission from your gate admin and a second screen for one minute while linking. Unofficial, not affiliated with PAL Electronics.

### 🆕 New: [Oref Alert – Pikud HaOref alerts](schemas/oref-alert)
Real-time Home Front Command alerts in SmartThings – direct connection to the official alerts feed, no Tasker / MacroDroid / phone needed. Alert, pre-alert, event ended, time to shelter, and a contact sensor for Routines. Supplements, not replaces, the official app.

### 🆕 New: [Voice Box – Alexa skill](alexa-skills/voice-box)
Your own audio messages on Alexa – upload any recording, TTS or short music clip and play it by voice or from a Routine. Free, no ads – no more My Pod. [Enable in the Alexa store](https://www.amazon.com/dp/B0H8GGHJNB/) · Upload: https://tinyurl.com/voicebox-il

### 🆕 New: [Z-Wave Window Treatment SD LAN](drivers/zwave-window-treatment-sd-lan)
For Fibaro Roller Shutter 4 (FGR-224) blinds that keep showing "offline" or don't respond from the app. Adds an always-online "(App)" device with open / close / pause and a slider (works with routines, Alexa and SharpTools), automatic command retries, a live position display while the blind moves, and an estimated position when you stop it mid-way. Based on Mariano's Z-Wave Window Treatment Mc, so all its other blinds are still supported.

### 🆕 New: [ZXT-120 SD](drivers/zxt-120-sd)
For the Remotec ZXT-120 Z-Wave AC IR extender. Fixes "Mode shows only OFF" in the app and SharpTools, shows Cooling/Heating like a WiFi AC, and adds IR power and temperature refresh settings to save battery. Switch from Remotec's driver without re-pairing.

### 🆕 New: [WiFi Presence SD](drivers/wifi-presence-sd)
Phone presence by home WiFi – no GPS, no app, any phone. Runs locally on the hub.
## Offline Devices Monitor
Daily Telegram / Pushover alert listing your offline SmartThings devices – no PAT, no SharpTools.
👉 https://tinyurl.com/st-offline-monitor · [Details](OfflineDevicesMonitor/README.md)
## Edge Drivers
Install from the **Shai D. Shared Drivers** channel:

👉 **[Join the channel](https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL)** → enroll your hub → Available Drivers → install.

| Driver | Supported Devices |
|---|---|
| Generic Google TV | [LAN](drivers/generic-google-tv#supported-devices) |
| LG TV webOS | [LAN](drivers/lg-tv-webos#supported-devices) |
| ONVIF Camera NVR SD (Hikvision) | [LAN](drivers/onvif-camera-nvr-sd#supported-devices) |
| RF Cloner 8ch (Tuya) | [1 Zigbee model](drivers/rf-cloner-8ch#supported-devices) |
| Zigbee Leakage Sensor SD | [30 Zigbee models](drivers/zigbee-leakage-sensor-sd#supported-devices) |
| Zigbee Multi Switch Light Curtain SD | [20 Zigbee models](drivers/zigbee-multi-switch-light-curtain-sd#supported-devices) |
| Zigbee Multi Switch Child SD (source only, not in channel) | [14 Zigbee models](drivers/zigbee-multi-switch-child-sd#supported-devices) |
| Zigbee Switch SD | [129 Zigbee models](drivers/zigbee-switch-sd#supported-devices) |
| Zigbee Siren SD | [13 Zigbee models](drivers/zigbee-siren-sd#supported-devices) |
| Z-Wave Window Treatment SD LAN | [22 Z-Wave models](drivers/zwave-window-treatment-sd-lan#supported-devices) |
| WiFi Presence SD | [Any phone (LAN)](drivers/wifi-presence-sd#supported-devices) |
| ZXT-120 SD (Remotec AC IR) | [1 Z-Wave model](drivers/zxt-120-sd#supported-devices) |
| Matter RVC SD (robot vacuums) | [Matter robot vacuums](drivers/matter-rvc-sd#supported-devices) |
| Matter RVC SD (robot vacuums) | [Matter robot vacuums](drivers/matter-rvc-sd#supported-devices) |
| Switcher Breeze | [LAN](drivers/switcher-breeze#supported-devices) |
| Switcher Touch LAN (community driver) | [LAN](drivers/switcher-touch-lan#supported-devices) |
| Dolphin Boiler SD (LAN) (source only, not in channel) | [LAN](drivers/dolphin-boiler-sd-lan#supported-devices) |

## Schema Connectors (cloud, AWS Lambda)
| Integration | Install | Link valid until | Source |
|---|---|---|---|
| ARAD Water Meter | [Invite link](https://invitations.smartthings.com/schemaApp/2603bf6b-b9bb-4b12-ba47-2ba10dd2cd1c) | 2026-12-28 | [code](schemas/arad-water-meter) |
| Dolphin Boiler | [Invite link](https://invitations.smartthings.com/schemaApp/01bf1b64-0407-4404-b7d4-7868fea86e90) | 2026-12-28 | [code](schemas/dolphin-boiler) |
| IEC Electric Meter | [Invite link](https://invitations.smartthings.com/schemaApp/bfa6ae90-3d2a-49ec-91b3-a73b450db3c9) | 2026-12-28 | [code](schemas/iec-electric-meter) |
| LG ThinQ Laundry | [Invite link](https://invitations.smartthings.com/schemaApp/3668caff-6ae6-49af-9ddf-f7a539644681) | 2026-12-28 | [code](schemas/lg-thinq-laundry) |
| LG ThinQ Fridge | [Invite link](https://invitations.smartthings.com/schemaApp/c1375c10-a249-408c-9f1f-79e06fb9e97f) | 2026-12-28 | [code](schemas/lg-thinq-fridge) |
| Shabbat Switch | [Invite link](https://invitations.smartthings.com/schemaApp/ef7c080a-7215-457a-84fb-39455a7ae041) | 2026-12-28 | [code](schemas/shabbat-switch) |
| Tadiran AC | [Invite link](https://invitations.smartthings.com/schemaApp/fc555213-b82c-4ec7-b9b1-07b5e5961172) | 2026-12-28 | [code](schemas/tadiran-ac) |
| Tornado AC | [Invite link](https://invitations.smartthings.com/schemaApp/e5a4a84a-76f6-480c-bd6b-21e4377ced26) | 2026-12-28 | [code](schemas/tornado-ac) |
| Electra AC | [Invite link](https://invitations.smartthings.com/schemaApp/e31442ac-699e-4312-af7f-aaa1e7e4f8c7) | 2026-12-28 | [code](schemas/electra-ac) |
| Oref Alert (Pikud HaOref) | [Invite link](https://invitations.smartthings.com/schemaApp/d65b4e00-1f64-4265-83e9-6e6ad4c1fd0c) | 2026-12-28 | [docs](schemas/oref-alert) |
| PalGate | [Invite link](https://invitations.smartthings.com/schemaApp/59ea7b2a-b98e-43fe-91b9-f3640dac5f92) | 2026-12-28 | [code](schemas/palgate) |
| Xiaomi Heater | [Invite link](https://invitations.smartthings.com/schemaApp/f0d6dce5-5a29-43e0-bde4-93a7b9791555) | 2027-01-07 | [code](schemas/xiaomi-heater) |

> ### ⚠️ LG ThinQ Laundry / Fridge setup — IMPORTANT
> **In the login form, enter the country your LG ACCOUNT is registered in — NOT the country where the appliance is.**
> Example: LG account registered in the US, washer located in Indonesia → type **US** (typing ID gives "Not allowed api call").
> Not sure? Open the LG ThinQ app → Settings → check the country/region of your account.
> Token (PAT): <https://connect-pat.lgthinq.com> (native LG account only, not Google/Facebook/Apple login).

Invite links are renewed about every 30 days. If a link has expired, ask in the Facebook group.

Secrets (client secrets, tokens, passwords, AWS account ID) are not included.
Set them as Lambda environment variables when deploying your own copy.

## Alexa Skills
| Skill | Install | Source |
|---|---|---|
| Voice Box | [Alexa store](https://www.amazon.com/dp/B0H8GGHJNB/) | [code](alexa-skills/voice-box) |

## Legacy
Old Groovy device handlers (pre-Edge) are in `legacy-groovy/`.

## Supporters

Thank you to my supporters:

- Gil Rozenberg

<!-- ZIGBEE-MAP START -->
## 📡 Zigbee Live Map

Live map of your SmartThings Zigbee network, in the browser (PC or phone):
- **Signal map** – RSSI / LQI per device, refreshed every minute
- **Mesh** – real neighbor tables: who connects through whom, link quality per link, weak devices
- **Ghost removal** – ask a router to drop devices that were deleted from the app but are still in the mesh

**Open:** https://dotanshai.github.io/SmartThings/zigbee-map/

**Token:** create one at https://account.smartthings.com/tokens with *Devices → List all devices + See all devices* (add *Control all devices* for ghost removal). The token stays in your browser and is sent only to SmartThings.

The **Mesh** tab is built from neighbor tables reported by routers (plugs, switches, bulbs, repeaters) running the ✓ drivers below. Battery devices appear automatically through their parent router.

## Edge drivers in my channel

[Join the channel](https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL)

| Driver | Mesh | Code |
|---|---|---|
| rf-cloner-8ch | ✓ | [source](rf-cloner-8ch) |
| Zigbee Multi Switch and Child SD | ✓ | [source](drivers/zigbee-driver-SD) |
| Zigbee Multi Switch Light Curtain SD | ✓ | [source](drivers/zigbee-multi-switch-light-curtain-sd) |
| Zigbee Range Extender SD | ✓ | [source](drivers/zigbee-range-extender-SD) |
| Zigbee Switch Power SD | ✓ | [source](drivers/zigbee-switch-power-v5-SD) |
| Zigbee Switch SD | ✓ | [source](drivers/zigbee-switch-sd) |
| Zigbee Thing SD | ✓ | [source](drivers/zigbee-thing-mc-htlm-text-SD) |
| Zigbee Window Treatment SD | ✓ | [source](drivers/Zigbee%20Window%20Treatment%20SD) |
| Aqara/Xiaomi Switch and Button SD | ✓ | [source](drivers/xiaomi-switch-sd) – fork of [veonua/smartthingsedge-xiaomi](https://github.com/veonua/smartthingsedge-xiaomi) |
| zigbee_siren_sd_metrics_v2 | ✓ | [source](drivers/zigbee-siren-sd) |
| Generic Google TV |  | [source](drivers/generic-google-tv) |
| LG TV webOS |  | [source](drivers/lg-tv-webos) |
| ONVIF Camera NVR SD |  | [source](drivers/onvif-camera-nvr-sd) |
| WiFi Presence SD |  | [source](drivers/wifi-presence-sd) |
| Zigbee Leakage Sensor SD |  | [source](drivers/zigbee-leakage-sensor-sd) |
| Z-Wave Window Treatment SD LAN | ✓ Z-Wave route | [source](drivers/zwave-window-treatment-sd-lan) |
| ZXT-120 SD | ✓ Z-Wave route | [source](drivers/zxt-120-sd) |
| Z-Wave Switch SD | ✓ Z-Wave route | [source](drivers/zwave-switch-sd) – fork of the SmartThings stock Z-Wave Switch driver |
| Z-Wave Range Extender SD | ✓ Z-Wave route | [source](drivers/zwave-range-extender-sd) – fork of the SmartThings stock Z-Wave Range Extender driver |
| Matter RVC SD |  | [source](drivers/matter-rvc-sd) - fork of the SmartThings stock Matter RVC driver |
| Matter RVC SD |  | [source](drivers/matter-rvc-sd) - fork of the SmartThings stock Matter RVC driver |
### 🏠 Floor plan mode
- In the **Mesh** tab click **Upload plan…** and choose a PNG/JPG of your apartment (screenshot a PDF first).
- Drag each device to its room – it stays pinned; right-click a device to un-pin it.
- Links and the click-to-see route to the hub are drawn on top of your plan.
- Your plan is saved **only in your browser** – it is never uploaded.
- **Export layout** saves the plan + positions to a file; **Import layout** loads it on another browser, PC or phone.
- **+ Floor** adds another level (or the stairs); switch floors from the selector. Devices on other floors show faded at the edge with their links.

### 🔄 Live routes
- **Scan now** asks every SD router to report its tables immediately (token needs *Control all devices*); otherwise they report every 15 min.
- **History** (in *Parent/child links only*): faded dotted lines show earlier parents / next hops – useful after adding a repeater. **Clear history** starts fresh.
- A router that misses two neighbor polls is marked **offline** by the SD drivers within ~3 min, and its stale table is ignored by the map.
<!-- ZIGBEE-MAP END -->

<!-- ZWAVE-MAP START -->
## 🕸️ Z-Wave Route Map

Map of your SmartThings Z-Wave network, in the browser (PC or phone):
- **Routes** – the last working route the hub stores for each device: hub → repeaters → device, drawn as rings by hop count
- **Repeaters** – which devices relay for which, and how many routes depend on each one
- **Failed messages** – sent / received / failed counters per device, colored by failure rate

**Open:** https://dotanshai.github.io/SmartThings/zwave-map/

**Token:** same as the Zigbee map (*Devices → List all devices + See all devices*). The token stays in your browser and is sent only to SmartThings.

SmartThings does not expose Z-Wave neighbor tables, so this map shows routes, not neighbors. **The routes are the hub's stored snapshot, not live:** in testing they did not change with traffic, driver restarts or switches, a Z-Wave repair or a hub reboot, and recently added devices have none. Each route carries the date the hub stored it (shown on the map) - on the author's hub every route dates from March 2024, so treat the map as the mesh's historical structure. A device shows its route only if its driver publishes it (the *Z-Wave route* drivers in the table above). Repeaters that do not report still appear, labelled from your device list. Nodes the hub routes through that are not in your device list show as **? node XX**.

**Floor plan:** tick *Floor plan* and drag each device to its room – it stays pinned (right-click to un-pin). The plans and floors are shared with the Zigbee map in the same browser; *Export / Import layout* moves them to another browser or phone.
<!-- ZWAVE-MAP END -->
