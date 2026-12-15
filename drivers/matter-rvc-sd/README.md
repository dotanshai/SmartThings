# Matter RVC SD

SmartThings Edge driver. Install from the **Shai D. Shared Drivers** channel: [Join the channel](https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL)

Fork of the SmartThings stock **Matter RVC** driver with one fix: **Go Home ends the cleaning job.**

## The problem

With the stock driver, Go Home leaves the job **paused**. The robot docks showing *Paused*, the next Start resumes the old job, and room selection is rejected with *"cannot set the Selected Areas while the device is running"* (INVALID_IN_MODE).

## The fix

Go Home first sets the run mode to **Idle** (ends the job), then sends GoHome 3 seconds later. The robot docks as *Docked / Charging*, so room selection and a new Start work. If the robot has no Idle mode, it falls back to a plain GoHome.

Everything else is identical to the stock driver. This fork does not get Samsung's updates automatically.

## Supported Devices

| Device | Notes |
|---|---|
| Any Matter robot vacuum (device type 0x0074) | Same devices as the stock Matter RVC driver |
| Ecovacs Deebot T50 (Matter over WiFi) | Tested |

## Switching from the stock driver (no re-pairing, same device ID)

```powershell
smartthings edge:drivers:switch <deviceId> --hub <hubId> --driver <Matter RVC SD driverId> --include-non-matching
```

Or in the SmartThings app: device > menu > Driver > Select different driver > Matter RVC SD.