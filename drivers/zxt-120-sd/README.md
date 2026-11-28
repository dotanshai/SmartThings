# ZXT-120 SD

SmartThings Edge driver. Install from the **Shai D. Shared Drivers** channel: [Join the channel](https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL)

Replacement driver for the **Remotec ZXT-120** Z-Wave AC IR extender. Fixes the "Mode shows only OFF" problem in the SmartThings app and SharpTools, and adds battery-saving settings.

## Supported Devices

| Device | Manufacturer / Type / ID |
|---|---|
| Remotec ZXT-120 (EU / AU / US / IN / RU) | 0x5254 / 0x0100, 0x0101, 0x0102 / 0x8377 |

## What it does

- Full mode list: **Off, Cool, Heat, Dry, Fan** – always shown, even if the unit reports only "off"
- Tile updates immediately after each command (the ZXT-120 can't read the AC back)
- Operating state: Cooling / Heating / Fan only / Idle – so the SharpTools thermostat tile looks like a WiFi AC
- Cooling and heating setpoints 16–30 °C, fan Auto / On, room temperature, battery

## Settings

- **IR emitter power (param 28)** – *Normal* saves battery, *High* (default) if the AC misses commands
- **AC IR code number (param 27)** – 0 = keep the code already stored in the unit
- **Temperature refresh (minutes)** – default 60, 0 = off. Each refresh uses a little battery.

## Switching an existing ZXT-120 (no re-pairing, same device ID)

```powershell
smartthings edge:drivers:switch <deviceId> --hub <hubId> --driver <ZXT-120 SD driverId> --include-non-matching
```

To go back, run the same command with the previous driver's ID.

## Notes

- Not supported: IR learning (use Remotec's driver if you need it) and Auto mode (most AC code sets have no Auto command).
- On batteries the ZXT-120 listens for commands all the time (FLiRS), so batteries last months, not years. USB 5V power is better if possible; lithium AAAs help.
- The AC is not synced if someone uses the original remote.
