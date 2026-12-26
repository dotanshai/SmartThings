# SmartThings Offline Report (PC version)

A daily message listing your **offline SmartThings devices**, sent to **ntfy** (free push app), **Telegram**, **Pushover** and/or **WhatsApp** (free via [CallMeBot](https://www.callmebot.com), personal use).
Runs on your own Windows PC using the official SmartThings CLI and your own login, so **no paid SmartThings API plan is needed**.

Example message:

    SmartThings – offline devices (2)

    • Kitchen – Leak sensor
    • Office – Window sensor

    🔋 Low battery (< 20%):
    • Entrance – Door sensor (12%)

Optional **low battery** alert: set *Low battery below %* in the settings window (0 = off) to also list battery devices under that level.

Nothing is sent when everything is online and no battery is low.

## Quick install
1. Download the [SmartThings CLI](https://github.com/SmartThingsCommunity/smartthings-cli/releases) (`smartthings.exe`).
2. Open **PowerShell** and paste:

        [Net.ServicePointManager]::SecurityProtocol='Tls12'; $d="$env:USERPROFILE\SmartThings-Offline-Report"; New-Item -ItemType Directory -Force $d | Out-Null; foreach ($f in 'offline-report.ps1','settings.ps1','setup.ps1','icon.ico') { Invoke-WebRequest "https://raw.githubusercontent.com/dotanshai/SmartThings/main/OfflineDevicesMonitor/PC-Report/$f" -OutFile "$d\$f" }; $l=(New-Object -ComObject WScript.Shell).CreateShortcut("$env:USERPROFILE\Desktop\SmartThings Offline Report.lnk"); $l.TargetPath='powershell.exe'; $l.Arguments="-NoProfile -ExecutionPolicy Bypass -WindowStyle Minimized -File `"$d\settings.ps1`""; $l.IconLocation="$d\icon.ico,0"; $l.Save(); powershell -ExecutionPolicy Bypass -File "$d\settings.ps1"

3. In the settings window: browse to `smartthings.exe`, fill in Telegram and/or Pushover → **Scan devices** → tick devices to exclude → **Save & schedule** → **Send test now**.

Later, open the settings with the **SmartThings Offline Report** icon on your desktop.
## Requirements
- Windows PC that is on or asleep at the report time (it wakes the PC), and stays signed in to Windows
- [SmartThings CLI](https://github.com/SmartThingsCommunity/smartthings-cli/releases) (`smartthings.exe`)
- A Telegram bot (free, created with @BotFather), a Pushover account, and/or a free CallMeBot WhatsApp API key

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