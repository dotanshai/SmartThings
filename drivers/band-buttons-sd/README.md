# Band Buttons SD

SmartThings Edge (LAN) driver that creates a virtual device with **10 buttons** that can be pressed by an HTTP GET – e.g. from a **Xiaomi Smart Band** via the *Notify for Xiaomi* app (PRO), Tasker, or any browser.

## Install
1. Join the channel and install **Band Buttons SD**: https://bestow-regional.api.smartthings.com/invite/Q1jP7By0KVlL
2. SmartThings app: Add device → Scan nearby → **Band Buttons** appears.
3. The device page shows the URL, e.g. `http://<hub-ip>:<port>/press?b=` – add the button number (1–10).

## Usage
- `GET http://<hub-ip>:<port>/press?b=1` → Button 1 **pushed**
- Optional: set a *Secret key* in the device settings and add `&k=<key>` to the URL.
- Create SmartThings routines: *Band Buttons → Button N pressed → …*

## Xiaomi Band (Notify for Xiaomi)
- Button → slot 1–10 → **HTTP request**, Method **GET**, URL = device URL + slot number, Event name = label shown on the band.
- Button ⚙️ → **Notify music button** ON, **Vibrate alert** ON.
- Mi Fitness must stay installed (it relays the band presses).
- On the band: music screen → ⏮/⏭ to select → ▶ to run.

## Notes
- Local only: the phone must be on the home WiFi.
- Edge LAN drivers get a random port – after a hub reboot / driver update the port changes; copy the new URL from the device page.
- Android only (iOS doesn't allow apps to intercept band buttons).

## עברית בקצרה
דרייבר שיוצר מכשיר עם 10 כפתורים שנלחצים דרך כתובת HTTP – למשל מהצמיד של שיאומי דרך Notify for Xiaomi (PRO). מתקינים מהערוץ, סורקים מכשירים בקרבת מקום, מעתיקים את הכתובת מעמוד המכשיר ל-Notify, ויוצרים אוטומציות ב-ST.

☕ https://buymeacoffee.com/dotan_shai