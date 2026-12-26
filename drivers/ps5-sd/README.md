# PS5 Activity Switch SD

SmartThings Edge driver. Install from the **Shai D. Shared Drivers** channel: [Join the channel](https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL)

Shows if a PlayStation 5 is on, in rest mode or off. Runs locally on the hub, with nothing to install on the console.

## Supported Devices

| Device | Connection |
|---|---|
| PlayStation 5 | LAN (same network as the hub) |

## What it does

- Switch is **on** when the PS5 is on, and **off** in rest mode or when it is powered off - use it in Routines
- Status text: On (with the running app name when the PS5 reports it), Rest mode, Off
- Finds the PS5 again by itself if its IP address changes

## Install

1. Install the driver from the channel and turn the PS5 on.
2. SmartThings app: Add device > Scan nearby.

## Settings

- **Poll interval (seconds)** - 5 to 300, default 15
- **Debug info** - shows connection details on the device page

## Notes

- Read only: tapping the switch does not turn the PS5 on or off, it only checks the real state again.