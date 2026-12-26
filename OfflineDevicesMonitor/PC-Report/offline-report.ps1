param([switch]$Force)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$dir = $PSScriptRoot
$cfg = Get-Content (Join-Path $dir 'config.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$cli = $cfg.cli
$log = Join-Path $dir 'offline-report.log'
function Write-Log($m) { $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m"; Add-Content -Path $log -Value $line -Encoding UTF8; Write-Host $line }
function Invoke-Cli([string[]]$a) {
  $out = & $cli @a 2>$null
  if ($LASTEXITCODE -ne 0) { return $null }
  try { return (($out -join "`n") | ConvertFrom-Json) } catch { return $null }
}
if ($cfg.lang -eq 'en') {
  $T = @{ title = 'SmartThings – offline devices'; bat = 'Low battery'; batT = 'SmartThings – low battery'; ok = 'All devices are online ✓'; err = 'Error: could not read the device list. The SmartThings CLI may need to sign in again.' }
} else {
  $T = @{ title = 'SmartThings – מכשירים לא מחוברים'; bat = 'סוללה חלשה'; batT = 'SmartThings – סוללה חלשה'; ok = 'כל המכשירים מחוברים ✓'; err = 'שגיאה: לא ניתן לקרוא את רשימת המכשירים. ייתכן שצריך להתחבר מחדש ל-SmartThings CLI.' }
}
function Send-Report($title, $text) {
  if ($cfg.telegram -and $cfg.telegram.token -and $cfg.telegram.chatId) {
    try {
      $body = @{ chat_id = $cfg.telegram.chatId; text = "$title`n`n$text" } | ConvertTo-Json -Compress
      Invoke-RestMethod -Uri "https://api.telegram.org/bot$($cfg.telegram.token)/sendMessage" -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) | Out-Null
    } catch { Write-Log "Telegram failed: $($_.Exception.Message)" }
  }
  if ($cfg.whatsapp -and $cfg.whatsapp.phone -and $cfg.whatsapp.apiKey) {
    try {
      $u = 'https://api.callmebot.com/whatsapp.php?phone=' + [uri]::EscapeDataString($cfg.whatsapp.phone) + '&apikey=' + [uri]::EscapeDataString($cfg.whatsapp.apiKey) + '&text=' + [uri]::EscapeDataString("*$title*`n`n$text")
      Invoke-WebRequest -Uri $u -UseBasicParsing | Out-Null
    } catch { Write-Log "WhatsApp failed: $($_.Exception.Message)" }
  }
  if ($cfg.greenapi -and $cfg.greenapi.idInstance -and $cfg.greenapi.token -and $cfg.greenapi.phone) {
    try {
      $base = if ($cfg.greenapi.apiUrl) { ([string]$cfg.greenapi.apiUrl).TrimEnd('/') } else { 'https://api.green-api.com' }
      $chat = (([string]$cfg.greenapi.phone) -replace '[^0-9]', '') + '@c.us'
      $gaBody = @{ chatId = $chat; message = "*$title*`n`n$text" } | ConvertTo-Json -Compress
      Invoke-RestMethod -Uri "$base/waInstance$($cfg.greenapi.idInstance)/sendMessage/$($cfg.greenapi.token)" -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($gaBody)) | Out-Null
    } catch { Write-Log "Green-API failed: $($_.Exception.Message)" }
  }
  if ($cfg.ntfy -and $cfg.ntfy.topic) {
    try {
      $srv = if ($cfg.ntfy.server) { ([string]$cfg.ntfy.server).TrimEnd('/') } else { 'https://ntfy.sh' }
      $ntBody = @{ topic = [string]$cfg.ntfy.topic; title = $title; message = $text; tags = @('warning') } | ConvertTo-Json -Compress
      Invoke-RestMethod -Uri $srv -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($ntBody)) | Out-Null
    } catch { Write-Log "ntfy failed: $($_.Exception.Message)" }
  }
  if ($cfg.pushover -and $cfg.pushover.token -and $cfg.pushover.userKey) {
    try {
      $msg = if ($text.Length -gt 1000) { $text.Substring(0, 1000) } else { $text }
      $b = 'token=' + [uri]::EscapeDataString($cfg.pushover.token) + '&user=' + [uri]::EscapeDataString($cfg.pushover.userKey) + '&title=' + [uri]::EscapeDataString($title) + '&message=' + [uri]::EscapeDataString($msg)
      if ($cfg.pushover.sound) { $b += '&sound=' + [uri]::EscapeDataString($cfg.pushover.sound) }
      Invoke-RestMethod -Uri 'https://api.pushover.net/1/messages.json' -Method Post -ContentType 'application/x-www-form-urlencoded; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($b)) | Out-Null
    } catch { Write-Log "Pushover failed: $($_.Exception.Message)" }
  }
}
$devices = Invoke-Cli @('devices', '-j')
if (-not $devices) { Write-Log 'ERROR: device list failed (CLI sign-in?)'; Send-Report $T.title $T.err; exit 1 }
$devices = @($devices)
$rooms = @{}
foreach ($l in @(Invoke-Cli @('locations', '-j'))) {
  if (-not $l.locationId) { continue }
  foreach ($r in @(Invoke-Cli @('locations:rooms', '-l', $l.locationId, '-j'))) { if ($r.roomId) { $rooms[[string]$r.roomId] = $r.name } }
}
$ex = @($cfg.excluded)
$batMin = 0; if ($null -ne $cfg.battery) { $batMin = [int]$cfg.battery }
$lines = @(); $bat = @()
foreach ($d in $devices) {
  if ($ex -contains $d.deviceId) { continue }
  $name = if ($d.label) { $d.label } else { $d.name }
  $room = $rooms[[string]$d.roomId]
  $who = if ($room) { "$room – $name" } else { "$name" }
  $h = Invoke-Cli @('devices:health', $d.deviceId, '-j')
  if ($h -and $h.state -eq 'OFFLINE') { $lines += "• $who"; continue }
  if ($batMin -gt 0) {
    $comp = @($d.components | Where-Object { @($_.capabilities | ForEach-Object { $_.id }) -contains 'battery' }) | Select-Object -First 1
    if ($comp) {
      $s = Invoke-Cli @('devices:status', $d.deviceId, '-j')
      $v = $null; try { $v = $s.components.($comp.id).battery.battery.value } catch {}
      if ($null -ne $v -and "$v" -ne '' -and [double]$v -lt $batMin) { $bat += "• $who ($([int]$v)%)" }
    }
  }
}
$lines = @($lines | Sort-Object); $bat = @($bat | Sort-Object)
$parts = @(); if ($lines.Count -gt 0) { $parts += ($lines -join "`n") }
if ($bat.Count -gt 0) { $parts += ("🔋 $($T.bat) (< $batMin%):`n" + ($bat -join "`n")) }
if ($lines.Count -gt 0) { $ttl = "$($T.title) ($($lines.Count))"; if ($bat.Count -gt 0) { $ttl += " + 🔋$($bat.Count)" } }
elseif ($bat.Count -gt 0) { $ttl = "$($T.batT) ($($bat.Count))" }
if ($parts.Count -gt 0) { Send-Report $ttl ($parts -join "`n`n") }
elseif ($Force) { Send-Report $T.title $T.ok }
Write-Log "OK: $($devices.Count) devices, $($lines.Count) offline$(if ($batMin -gt 0) { ", $($bat.Count) battery < $batMin%" })"
$all = @(Get-Content $log -Encoding UTF8)
if ($all.Count -gt 300) { $all | Select-Object -Last 200 | Set-Content $log -Encoding UTF8 }