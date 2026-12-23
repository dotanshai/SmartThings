[Console]::OutputEncoding = [Text.Encoding]::UTF8
$dir = $PSScriptRoot
Write-Host "`nSmartThings Offline Report - setup`n" -ForegroundColor Cyan
$def = @((Join-Path $dir 'smartthings.exe'), (Get-Command smartthings.exe -ErrorAction SilentlyContinue).Source) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$cli = Read-Host "Path to smartthings.exe [$def]"; if (-not $cli) { $cli = $def }
$cli = "$cli".Trim('"')
if (-not $cli -or -not (Test-Path $cli)) { Write-Host "smartthings.exe not found. Download it from https://github.com/SmartThingsCommunity/smartthings-cli/releases and run setup again." -ForegroundColor Red; exit 1 }
Write-Host "Checking your SmartThings login (a browser window may open to sign in)..."
& $cli locations | Out-Host
if ($LASTEXITCODE -ne 0) { Write-Host "SmartThings CLI sign-in failed." -ForegroundColor Red; exit 1 }
$lang = Read-Host "Message language: he / en [he]"; if ($lang -ne 'en') { $lang = 'he' }
$tg = $null
if ((Read-Host "Use Telegram? (y/n) [y]") -ne 'n') {
  Write-Host "In Telegram, open @BotFather, send /newbot, follow the steps and copy the token."
  $tok = (Read-Host "Bot token").Trim()
  Write-Host "Now open YOUR new bot in Telegram, press Start (or send 'hi'), then press Enter here."
  [void](Read-Host)
  $chat = $null
  try { $u = Invoke-RestMethod "https://api.telegram.org/bot$tok/getUpdates"; $chat = (@($u.result | Where-Object { $_.message }) | Select-Object -Last 1).message.chat.id } catch {}
  if (-not $chat) { $chat = Read-Host "Could not detect your chat automatically. Enter your chat ID" }
  $tg = [ordered]@{ token = $tok; chatId = [string]$chat }
  Write-Host "Telegram chat: $chat" -ForegroundColor Green
}
$po = $null
if ((Read-Host "Use Pushover? (y/n) [n]") -eq 'y') {
  Write-Host "Create an application at https://pushover.net/apps/build and copy its API token. Your User Key is on the pushover.net home page."
  $po = [ordered]@{ token = (Read-Host "Application API token").Trim(); userKey = (Read-Host "User Key").Trim(); sound = (Read-Host "Sound name (empty = default)").Trim() }
}
$wa = $null
if ((Read-Host "Use WhatsApp (free via CallMeBot)? (y/n) [n]") -eq 'y') {
  Write-Host "Open callmebot.com, follow the WhatsApp setup (add the bot, send the activation message) and copy the API key it sends you."
  $wa = [ordered]@{ phone = (Read-Host "Your WhatsApp number with country code, e.g. +972501234567").Trim(); apiKey = (Read-Host "CallMeBot API key").Trim() }
}
if (-not $tg -and -not $po -and -not $wa) { Write-Host "No notification channel chosen." -ForegroundColor Red; exit 1 }
$hour = Read-Host "Daily report hour 0-23 [5]"; if ($hour -notmatch '^\d{1,2}$' -or [int]$hour -gt 23) { $hour = 5 }
$cfg = [ordered]@{ cli = $cli; lang = $lang; telegram = $tg; pushover = $po; whatsapp = $wa; excluded = @() }
if ((Read-Host "Scan now to choose devices to exclude (offline on purpose)? Takes a few minutes. (y/n) [y]") -ne 'n') {
  $devs = @()
  try { $tmp = ((& $cli devices -j 2>$null) -join "`n") | ConvertFrom-Json; $devs = @($tmp) } catch {}
  $off = @(); Write-Host "Checking $($devs.Count) devices" -NoNewline
  foreach ($d in $devs) {
    Write-Host '.' -NoNewline
    try { $h = ((& $cli devices:health $d.deviceId -j 2>$null) -join "`n") | ConvertFrom-Json; if ($h.state -eq 'OFFLINE') { $off += $d } } catch {}
  }
  Write-Host ''
  if ($off.Count -eq 0) { Write-Host "No offline devices right now." }
  else {
    for ($i = 0; $i -lt $off.Count; $i++) { $n = if ($off[$i].label) { $off[$i].label } else { $off[$i].name }; Write-Host ("{0,3}. {1}" -f ($i + 1), $n) }
    $pick = Read-Host "Numbers to exclude, comma-separated (empty = none)"
    $cfg.excluded = @($pick -split '[,\s]+' | Where-Object { $_ -match '^\d+$' -and [int]$_ -ge 1 -and [int]$_ -le $off.Count } | ForEach-Object { $off[[int]$_ - 1].deviceId })
  }
}
[IO.File]::WriteAllText((Join-Path $dir 'config.json'), ($cfg | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
$script = Join-Path $dir 'offline-report.ps1'
$act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`""
$trg = New-ScheduledTaskTrigger -Daily -At ([datetime]::Today.AddHours([int]$hour))
$set = New-ScheduledTaskSettingsSet -StartWhenAvailable -WakeToRun -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 30)
Register-ScheduledTask -TaskName 'SmartThings Offline Report' -Action $act -Trigger $trg -Settings $set -Force | Out-Null
Write-Host "Scheduled daily at $([int]$hour):00. Sending a test report now (takes a few minutes)..." -ForegroundColor Green
& powershell -NoProfile -ExecutionPolicy Bypass -File $script -Force
Write-Host "`nDone. You should have received a message." -ForegroundColor Green