# Xiaomi Heater - SmartThings Schema Connector

Cloud-to-cloud SmartThings integration for Xiaomi / Smartmi Wi-Fi heaters (Mi Home / Xiaomi Home), tested on the **Mi Smart Space Heater S** (`zhimi.heater.mc2`). Other `zhimi.heater.*` models may work.

## Install
1. Open the invite link (see the main README) on your phone.
2. Tap **Link account** and log in with your **Xiaomi Home** account (Mi ID / email / phone + password).
3. If Xiaomi asks, type the captcha and the email verification code shown on the page.
4. Your heaters appear in SmartThings.

## Features
- On / Off, mode (Heat shows when actively heating)
- Target temperature (18-28 C), room temperature
- Child lock, notification sound, indicator light
- Scheduled turn-off (0-12 h)
- Dashboard tile: "On 22.1 C"
- Auto sync every 5 minutes: changes made in Xiaomi Home or on the heater itself appear in SmartThings within 5 minutes
- Multi-user: every user links their own Xiaomi account
- Region detected automatically (sg / de / i2 / us / ru / cn)

## Privacy
The Xiaomi password is used once to log in and is **not stored**. Only the Xiaomi session tokens are kept (AWS DynamoDB) so the integration can talk to the Xiaomi cloud.

## Files
- `lambda_function.py` - AWS Lambda (Python 3.12, standard library + boto3)
- `profile.json` - device profile
- `vconfig.json` - device presentation
- `icon.png` - app icon

Built by Shai D. (dotan_shai). Free for the community - https://buymeacoffee.com/dotan_shai