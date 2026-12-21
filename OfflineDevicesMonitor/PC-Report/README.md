# SmartThings Offline Report (PC version)

A daily message listing your **offline SmartThings devices**, sent to **Telegram** and/or **Pushover**.
Runs on your own Windows PC using the official SmartThings CLI and your own login, so **no paid SmartThings API plan is needed**.

Example message:

    SmartThings – offline devices (2)

    • Kitchen – Leak sensor
    • Office – Window sensor

Nothing is sent when everything is online.

## Requirements
- Windows PC that is on or asleep at the report time (it wakes the PC), and stays signed in to Windows
- [SmartThings CLI](https://github.com/SmartThingsCommunity/smartthings-cli/releases) (`smartthings.exe`)
- A Telegram bot (free, created with @BotFather) and/or a Pushover account

## Setup
1. Download this folder (`setup.ps1` and `offline-report.ps1`) to a folder on your PC.
2. Open PowerShell in that folder and run:

        powershell -ExecutionPolicy Bypass -File .\setup.ps1

3. Answer the questions: CLI path, language, Telegram and/or Pushover, report hour, and (optional) devices to exclude.
4. A test message is sent at the end.

Optional: in Windows Power Options, enable **Allow wake timers** so the PC can wake up for the report.

**Prefer a window?** Run `powershell -ExecutionPolicy Bypass -File .\settings.ps1` for a settings window: channels, schedule, a device list with exclude checkboxes, and a test button.

## Change settings / test / remove
- Change settings: run `setup.ps1` again, or edit `config.json`
- Send a test now: `powershell -ExecutionPolicy Bypass -File .\offline-report.ps1 -Force`
- Log: `offline-report.log`
- Remove: `Unregister-ScheduledTask -TaskName 'SmartThings Offline Report' -Confirm:$false`

## Privacy
Your tokens and settings stay in `config.json` on your PC. Nothing is sent anywhere except your own Telegram bot / Pushover account.

---
Free to use. If you find it useful: [☕ Buy me a coffee](https://buymeacoffee.com/dotan_shai)