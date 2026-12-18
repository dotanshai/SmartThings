# Band Buttons SD

SmartThings Edge (LAN) driver that creates a virtual device with **10 buttons**, pressed by a simple HTTP GET from your local network – e.g. from a **Xiaomi Smart Band** via the *Notify for Xiaomi* app, Tasker, or any browser.

## What you need
- SmartThings hub (Edge)
- Android phone
- *Notify for Xiaomi* with a **PRO** license (button actions are listed as a PRO feature)
- Recommended: **uninstall Mi Fitness** – Notify manages the band on its own, and the connection and sync are much more stable (in Notify: Watch & connection → Official app status → *Mi Fitness not installed*)

## Setup
1. Join the channel and install **Band Buttons SD**: https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL
2. SmartThings app → Add device → **Scan nearby** → **Band Buttons** appears.
3. The device page shows the URL, e.g. `http://<hub-ip>:<port>/press?b=` – copy it.
4. Install *Notify for Xiaomi* and connect it to the band (easiest: Xiaomi account sign-in).
5. Notify → **Button** → each slot (1–10) → **HTTP request**: URL = device URL + button number, Method **GET**, Event name = label shown on the band.
6. Notify → Button → ⚙️ → **Notify music button** ON, **Vibrate alert** ON.
7. SmartThings routine: *Band Buttons → Button N pressed → …*

## Usage
- On the band: music screen → ⏮/⏭ to select → ▶ to run (the band vibrates).
- The band shows your Event name followed by a zero-based number: **#0 = Button 1 … #9 = Button 10**.
- API: `GET http://<hub-ip>:<port>/press?b=1` → Button 1 **pushed**. Optional *Secret key* in device settings → add `&k=<key>`.


## Multiple bands (family members)
- Open the Band Buttons device → ⋮ → Settings → **Number of band devices** (1–5).
- Extra devices are created automatically: **Band Buttons 2, 3…** – rename them (e.g. "Hanit Band").
- Each device has its own 10 buttons and its own URL: `http://<hub-ip>:<port>/press?d=2&b=` (device 1 keeps `…/press?b=`).
- Each phone needs its own Notify for Xiaomi (PRO) and uses its own device URL.
## Notes
- Local only: the phone must be on the home WiFi.
- Edge LAN drivers get a random port – after a hub reboot / driver update the port changes; copy the new URL from the device page.
- With *Notify music button* on, the band's music screen is used for the buttons instead of music control.
- Android only – iOS doesn't allow apps to intercept band buttons. iPhone alternatives: Zigbee keychain button, or NFC tag + Shortcuts.

## Troubleshooting
- "Just a sec" on the band / Notify won't sync → toggle Bluetooth off/on.
- Still stuck → factory reset the band (a reboot isn't enough) and pair again with Notify.
- A slot fails with "Failed to connect" → its URL has an old port; copy the current one from the device page.

## עברית בקצרה
דרייבר שיוצר מכשיר עם 10 כפתורים שנלחצים דרך כתובת HTTP – למשל מהצמיד של שיאומי דרך Notify for Xiaomi (PRO). מומלץ להסיר את Mi Fitness. מתקינים מהערוץ, סורקים מכשירים בקרבת מקום, מעתיקים את הכתובת מעמוד המכשיר ל-Notify, ויוצרים אוטומציות ב-ST. בצמיד המספור מתחיל מ-0: ‎#0 = כפתור 1.

☕ https://buymeacoffee.com/dotan_shai