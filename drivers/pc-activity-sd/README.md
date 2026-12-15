# PC Activity SD

A SmartThings switch that is **On while a Windows PC is in use** (keyboard/mouse) and **Off when idle, locked, asleep or off**.
Useful for motion-based routines that turn off lights/A/C while you sit still at the computer.
Runs 100% locally (hub + home network). No cloud, no CLI, no login.

## Install
1. **Driver** - enroll in the channel and install **PC Activity SD**: https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL
2. **PC agent** - open **PowerShell as Administrator** and paste:

       irm https://raw.githubusercontent.com/dotanshai/SmartThings/main/drivers/pc-activity-sd/agent/install.ps1 | iex

   If your antivirus warns, choose Allow / Create exception.
3. **App** - **+ > Add device > Scan nearby**. The PC is added once as **PC Active - <PC name>**.
4. **Settings** - set **Idle minutes** (default 10) in the device settings.
5. **Routine** - add **PC Active: Off** as a condition.

The device page shows **PC status**, e.g. `Active since 21:02 · PID 1234`, `Idle since 21:10 · PID 1234` or `PC off / asleep / agent stopped`. Pull down to refresh.

## Uninstall
PowerShell as Administrator:

    irm https://raw.githubusercontent.com/dotanshai/SmartThings/main/drivers/pc-activity-sd/agent/uninstall.ps1 | iex

Then delete the device in the app.

## Notes
- PC and hub must be on the same home network (not a guest network).
- Agent log: `%LOCALAPPDATA%\PCActivity\agent.log`
- Ports: UDP 47811 (discovery), TCP 47812 (status), local network only.

## עברית בקצרה
מתג ב-SmartThings שדולק כשמשתמשים במחשב (מקלדת/עכבר) וכבה כשהמחשב לא בשימוש, נעול, ישן או כבוי.
1. להתקין את הדרייבר **PC Activity SD** מהערוץ (הקישור למעלה).
2. במחשב: PowerShell כמנהל, להדביק את פקודת ההתקנה למעלה.
3. באפליקציה: **+ > הוספת מכשיר > סריקה בסביבה**.
4. בהגדרות המכשיר: **Idle minutes** - כמה דקות בלי שימוש עד שהמתג כבה.
## Troubleshooting
- Device page status: **PC off / asleep**, **Agent stopped (PC is on)**, or **Blocked - check firewall/antivirus**.
- Turn on **Debug info** in the device settings to see connection details (IP, idle time, errors). Turn it off when done.
- Run the diagnostic in PowerShell. It copies a report to the clipboard, ready to paste in your message:

      irm https://raw.githubusercontent.com/dotanshai/SmartThings/main/drivers/pc-activity-sd/agent/diagnose.ps1 | iex

## תקלות
- להפעיל **Debug info** בהגדרות המכשיר כדי לראות פרטי חיבור.
- להריץ את פקודת האבחון למעלה ב-PowerShell ולהדביק את הדוח (מועתק אוטומטית) בתגובה.