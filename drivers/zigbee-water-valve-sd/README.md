# Zigbee Water Valve SD

SmartThings Edge driver. Install from the **Shai D. Shared Drivers** channel: [Join the channel](https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL)

For battery Tuya **TS0049** water valves / irrigation timers that use the standard On/Off cluster (0006) and Tuya's private cluster E001 for the timer.

## Supported Devices

| Device | Manufacturer | Model | Tested |
|---|---|---|---|
| Haozee HZ-WT02 | `_TZ3000_kz1anoi8` | `TS0049` | Yes |
| Moes ZWV-YC | `_TZ3000_ogjpfoyn` | `TS0049` | Not yet |
| Moes ZWV-YC | `_TZ3000_cjfmu5he` | `TS0049` | Not yet |
| Moes ZWV-YC | `_TZ3000_mq4wujmp` | `TS0049` | Not yet |
| Moes ZWV-YC | `_TZ3000_5af5r192` | `TS0049` | Not yet |

## What it does

- Open / close from the tile, the device page and Routines
- Minutes left on the tile while the valve is open
- Battery %, LQI / RSSI
- Hub backup: if the valve does not report closed 1 minute after its time is up, the hub sends close (up to 10 tries)

## Settings

- **Auto-close minutes (0 = no timer)** - 0 to 1440, default 10. The time is sent to the valve, which closes by itself.
- With 0, the valve gets the longest time in Tuya's spec (24 hours) and the hub backup is off.

## Notes

- For a different watering time per Routine, set 0 or a long time here and close the valve from the Routine.
- The valve is battery powered and sleeps, so it can take a few seconds to react.
- TS0049 valves that use cluster EF00 (for example `_TZ3210_0jxeoadc`) are not supported.
- The profile uses the custom capabilities `vehiclepatch55148.valveTimer` and `vehiclepatch55148.signalMetrics`.