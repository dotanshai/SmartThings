Add-Type -AssemblyName System.Windows.Forms, System.Drawing
# own taskbar button with our icon (instead of being grouped under PowerShell)
try { if (-not ('ST.AppId' -as [type])) { Add-Type -Namespace ST -Name AppId -MemberDefinition '[DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);' }; [void][ST.AppId]::SetCurrentProcessExplicitAppUserModelID('ShaiD.SmartThingsOfflineReport') } catch {}
[System.Windows.Forms.Application]::EnableVisualStyles()
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$dir = $PSScriptRoot
$cfgPath = Join-Path $dir 'config.json'
$report = Join-Path $dir 'offline-report.ps1'
$log = Join-Path $dir 'offline-report.log'
$TASK = 'SmartThings Offline Report'
$UI_SCALE = 1.25   # window size: 1.0 = small, 1.25 = default, 1.5 = large
$cfg = $null
if (Test-Path $cfgPath) { try { $cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json } catch {} }
$script:excluded = @(); if ($cfg -and $cfg.excluded) { $script:excluded = @($cfg.excluded) }
$script:closing = $false

function P($x, $y) { New-Object Drawing.Point($x, $y) }
function S($w, $h) { New-Object Drawing.Size($w, $h) }
function Add-Ctl($parent, $type, $props) { $c = New-Object "Windows.Forms.$type"; foreach ($k in $props.Keys) { $c.$k = $props[$k] }; $parent.Controls.Add($c); return $c }
function Msg($t) { [void][Windows.Forms.MessageBox]::Show($t, 'SmartThings Offline Report') }
function Set-Status($t) { $lblStatus.Text = $t; [Windows.Forms.Application]::DoEvents() }
function CliJson([string[]]$a) {
  $exe = $tbCli.Text.Trim('"')
  $o = & $exe @a 2>$null
  if ($LASTEXITCODE -ne 0) { return $null }
  try { return (($o -join "`n") | ConvertFrom-Json) } catch { return $null }
}

$form = New-Object Windows.Forms.Form
$form.Text = 'SmartThings Offline Report - Settings'; $form.ClientSize = S 800 758; $form.StartPosition = 'CenterScreen'
$form.Font = New-Object Drawing.Font('Segoe UI', 9); $form.FormBorderStyle = 'FixedDialog'; $form.MaximizeBox = $false; $ip = Join-Path $dir 'icon.ico'; if (Test-Path $ip) { $form.Icon = New-Object Drawing.Icon($ip) }

$gbCli = Add-Ctl $form 'GroupBox' @{ Text = 'SmartThings CLI'; Location = (P 10 8); Size = (S 780 58) }
[void](Add-Ctl $gbCli 'Label' @{ Text = 'smartthings.exe'; Location = (P 12 25); AutoSize = $true })
$tbCli = Add-Ctl $gbCli 'TextBox' @{ Location = (P 110 22); Size = (S 420 23) }
$btnBrowse = Add-Ctl $gbCli 'Button' @{ Text = 'Browse...'; Location = (P 536 20); Size = (S 80 26) }
$btnCheck = Add-Ctl $gbCli 'Button' @{ Text = 'Check login'; Location = (P 622 20); Size = (S 145 26) }

$gbNot = Add-Ctl $form 'GroupBox' @{ Text = 'Notifications'; Location = (P 10 72); Size = (S 780 288) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Message language'; Location = (P 12 27); AutoSize = $true })
$cbLang = Add-Ctl $gbNot 'ComboBox' @{ Location = (P 130 23); Size = (S 120 23); DropDownStyle = 'DropDownList' }
[void]$cbLang.Items.AddRange(@('Hebrew', 'English'))
$chkTg = Add-Ctl $gbNot 'CheckBox' @{ Text = 'Telegram'; Location = (P 12 58); Size = (S 90 22) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Bot token'; Location = (P 110 61); AutoSize = $true })
$tbTgTok = Add-Ctl $gbNot 'TextBox' @{ Location = (P 180 57); Size = (S 200 23) }
$btnTgHelp = Add-Ctl $gbNot 'Button' @{ Text = 'How?'; Location = (P 386 55); Size = (S 64 26) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Chat ID'; Location = (P 460 61); AutoSize = $true })
$tbTgChat = Add-Ctl $gbNot 'TextBox' @{ Location = (P 515 57); Size = (S 140 23) }
$btnDetect = Add-Ctl $gbNot 'Button' @{ Text = 'Detect chat'; Location = (P 662 55); Size = (S 105 26) }
$chkPo = Add-Ctl $gbNot 'CheckBox' @{ Text = 'Pushover'; Location = (P 12 92); Size = (S 90 22) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'App token'; Location = (P 110 95); AutoSize = $true })
$tbPoTok = Add-Ctl $gbNot 'TextBox' @{ Location = (P 180 91); Size = (S 270 23) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'User key'; Location = (P 460 95); AutoSize = $true })
$tbPoKey = Add-Ctl $gbNot 'TextBox' @{ Location = (P 515 91); Size = (S 252 23) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Sound'; Location = (P 110 124); AutoSize = $true })
$cbSound = Add-Ctl $gbNot 'ComboBox' @{ Location = (P 180 120); Size = (S 270 23); DropDownStyle = 'DropDown' }
[void]$cbSound.Items.AddRange(@('', 'pushover', 'bike', 'bugle', 'cashregister', 'classical', 'cosmic', 'falling', 'gamelan', 'incoming', 'intermission', 'magic', 'mechanical', 'pianobar', 'siren', 'spacealarm', 'tugboat', 'alien', 'climb', 'persistent', 'echo', 'updown', 'vibrate', 'none'))
$btnSounds = Add-Ctl $gbNot 'Button' @{ Text = 'Load my sounds'; Location = (P 460 118); Size = (S 140 26) }

$chkWa = Add-Ctl $gbNot 'CheckBox' @{ Text = 'WA CallMeBot'; Location = (P 12 154); Size = (S 100 22) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Phone'; Location = (P 110 157); AutoSize = $true })
$tbWaPhone = Add-Ctl $gbNot 'TextBox' @{ Location = (P 180 153); Size = (S 270 23) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'API key'; Location = (P 460 157); AutoSize = $true })
$tbWaKey = Add-Ctl $gbNot 'TextBox' @{ Location = (P 515 153); Size = (S 140 23) }
$btnWaHelp = Add-Ctl $gbNot 'Button' @{ Text = 'Get free key'; Location = (P 662 151); Size = (S 105 26) }

$chkGa = Add-Ctl $gbNot 'CheckBox' @{ Text = 'WA Green-API'; Location = (P 12 188); Size = (S 100 22) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Instance'; Location = (P 110 191); AutoSize = $true })
$tbGaId = Add-Ctl $gbNot 'TextBox' @{ Location = (P 180 187); Size = (S 110 23) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Token'; Location = (P 298 191); AutoSize = $true })
$tbGaTok = Add-Ctl $gbNot 'TextBox' @{ Location = (P 345 187); Size = (S 310 23) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'URL'; Location = (P 460 225); AutoSize = $true })
$tbGaUrl = Add-Ctl $gbNot 'TextBox' @{ Location = (P 515 221); Size = (S 252 23); Text = 'https://api.green-api.com' }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Phone'; Location = (P 110 225); AutoSize = $true })
$tbGaPhone = Add-Ctl $gbNot 'TextBox' @{ Location = (P 180 221); Size = (S 270 23) }
$btnGaHelp = Add-Ctl $gbNot 'Button' @{ Text = 'How?'; Location = (P 662 185); Size = (S 105 26) }

$tt = New-Object Windows.Forms.ToolTip; $tt.SetToolTip($chkWa, 'WhatsApp via CallMeBot - free, personal use. Uses the Phone + API key on this row.'); $tt.SetToolTip($chkGa, 'WhatsApp via GREEN-API - free Developer plan. Uses the Instance, Token, Phone and URL on these rows.')
$chkNt = Add-Ctl $gbNot 'CheckBox' @{ Text = 'ntfy (free)'; Location = (P 12 256); Size = (S 100 22) }
[void](Add-Ctl $gbNot 'Label' @{ Text = 'Topic'; Location = (P 110 259); AutoSize = $true })
$tbNtTopic = Add-Ctl $gbNot 'TextBox' @{ Location = (P 180 255); Size = (S 270 23) }
$btnNtNew = Add-Ctl $gbNot 'Button' @{ Text = 'New topic'; Location = (P 460 253); Size = (S 110 26) }
$btnNtHelp = Add-Ctl $gbNot 'Button' @{ Text = 'How?'; Location = (P 662 253); Size = (S 105 26) }
$gbSch = Add-Ctl $form 'GroupBox' @{ Text = 'Schedule'; Location = (P 10 366); Size = (S 780 52) }
[void](Add-Ctl $gbSch 'Label' @{ Text = 'Daily report at'; Location = (P 12 24); AutoSize = $true })
$nud = Add-Ctl $gbSch 'NumericUpDown' @{ Location = (P 110 21); Size = (S 50 23); Minimum = 0; Maximum = 23 }
[void](Add-Ctl $gbSch 'Label' @{ Text = ':00'; Location = (P 164 24); AutoSize = $true })
$chkWake = Add-Ctl $gbSch 'CheckBox' @{ Text = 'Wake the PC from sleep'; Location = (P 200 22); Size = (S 200 22) }
[void](Add-Ctl $gbSch 'Label' @{ Text = 'Low battery below'; Location = (P 430 24); AutoSize = $true })
$nudBat = Add-Ctl $gbSch 'NumericUpDown' @{ Location = (P 550 21); Size = (S 50 23); Minimum = 0; Maximum = 100 }
[void](Add-Ctl $gbSch 'Label' @{ Text = '%  (0 = off)'; Location = (P 604 24); AutoSize = $true })

$gbDev = Add-Ctl $form 'GroupBox' @{ Text = 'Devices - tick to exclude from the report, click a column title to sort'; Location = (P 10 424); Size = (S 780 262) }
$btnScan = Add-Ctl $gbDev 'Button' @{ Text = 'Scan devices'; Location = (P 12 22); Size = (S 120 28) }
$lblScan = Add-Ctl $gbDev 'Label' @{ Text = ''; Location = (P 140 28); Size = (S 250 20) }
$prog = Add-Ctl $gbDev 'ProgressBar' @{ Location = (P 400 24); Size = (S 367 22) }
$lv = Add-Ctl $gbDev 'ListView' @{ Location = (P 12 58); Size = (S 756 194); View = 'Details'; CheckBoxes = $true; FullRowSelect = $true; GridLines = $true }
[void]$lv.Columns.Add('Device (tick = exclude)', 300); [void]$lv.Columns.Add('Room', 210); [void]$lv.Columns.Add('Status', 120); [void]$lv.Columns.Add('Battery', 90)
if (-not ('LvSorter' -as [type])) {
Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @"
using System; using System.Collections; using System.Windows.Forms;
public class LvSorter : IComparer {
  public int Col = 0; public int Order = 1;
  public int Compare(object a, object b) {
    ListViewItem x = (ListViewItem)a, y = (ListViewItem)b;
    string s1 = Col < x.SubItems.Count ? x.SubItems[Col].Text : "";
    string s2 = Col < y.SubItems.Count ? y.SubItems[Col].Text : "";
    double n1, n2; int r;
    bool b1 = Double.TryParse(s1.TrimEnd('%'), out n1), b2 = Double.TryParse(s2.TrimEnd('%'), out n2);
    if (b1 && b2) r = n1.CompareTo(n2); else if (b1) r = -1; else if (b2) r = 1;
    else r = String.Compare(s1, s2, StringComparison.CurrentCultureIgnoreCase);
    if (r == 0) r = String.Compare(x.Text, y.Text, StringComparison.CurrentCultureIgnoreCase);
    return r * Order;
  }
}
"@
}
$script:sorter = New-Object LvSorter
$lv.Add_ColumnClick({ param($sender, $e)
  if ($script:sorter.Col -eq $e.Column) { $script:sorter.Order = -$script:sorter.Order } else { $script:sorter.Col = $e.Column; $script:sorter.Order = 1 }
  $lv.ListViewItemSorter = $script:sorter; $lv.Sort()
})

$btnSave = Add-Ctl $form 'Button' @{ Text = 'Save && schedule'; Location = (P 10 694); Size = (S 150 30) }
$btnTest = Add-Ctl $form 'Button' @{ Text = 'Send test now'; Location = (P 166 694); Size = (S 130 30) }
$btnRemove = Add-Ctl $form 'Button' @{ Text = 'Remove schedule'; Location = (P 302 694); Size = (S 140 30) }
$btnLog = Add-Ctl $form 'Button' @{ Text = 'Open log'; Location = (P 448 694); Size = (S 100 30) }
$lblStatus = Add-Ctl $form 'Label' @{ Text = 'Ready.'; Location = (P 10 732); Size = (S 780 20); UseMnemonic = $false }

# ---- load current settings ----
$def = @((Join-Path $dir 'smartthings.exe'), (Join-Path (Split-Path $dir -Parent) 'smartthings.exe'), (Get-Command smartthings.exe -ErrorAction SilentlyContinue).Source) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$tbCli.Text = if ($cfg -and $cfg.cli) { $cfg.cli } else { "$def" }
$cbLang.SelectedIndex = if ($cfg -and $cfg.lang -eq 'en') { 1 } else { 0 }
if ($cfg -and $cfg.telegram) { $chkTg.Checked = $true; $tbTgTok.Text = $cfg.telegram.token; $tbTgChat.Text = [string]$cfg.telegram.chatId }
if ($cfg -and $cfg.pushover) { $chkPo.Checked = $true; $tbPoTok.Text = $cfg.pushover.token; $tbPoKey.Text = $cfg.pushover.userKey; $cbSound.Text = $cfg.pushover.sound }
if ($cfg -and $cfg.whatsapp) { $chkWa.Checked = $true; $tbWaPhone.Text = [string]$cfg.whatsapp.phone; $tbWaKey.Text = [string]$cfg.whatsapp.apiKey }
if ($cfg -and $cfg.greenapi) { $chkGa.Checked = $true; $tbGaId.Text = [string]$cfg.greenapi.idInstance; $tbGaTok.Text = [string]$cfg.greenapi.token; if ($cfg.greenapi.apiUrl) { $tbGaUrl.Text = [string]$cfg.greenapi.apiUrl }; $tbGaPhone.Text = [string]$cfg.greenapi.phone }
if ($cfg -and $cfg.ntfy) { $chkNt.Checked = $true; $tbNtTopic.Text = [string]$cfg.ntfy.topic }
$tt.SetToolTip($nudBat, 'Also list devices whose battery is below this % (0 = off). Offline and excluded devices are skipped.')
$nudBat.Value = if ($cfg -and $null -ne $cfg.battery) { [int]$cfg.battery } else { 0 }
$t = Get-ScheduledTask -TaskName $TASK -ErrorAction SilentlyContinue
if ($t) { try { $nud.Value = ([datetime]$t.Triggers[0].StartBoundary).Hour } catch { $nud.Value = 5 }; $chkWake.Checked = [bool]$t.Settings.WakeToRun; $lblStatus.Text = "Scheduled task found: daily at $($nud.Value):00. $($script:excluded.Count) device(s) excluded." }
else { $nud.Value = 5; $chkWake.Checked = $true; $lblStatus.Text = 'Not scheduled yet. Fill in the settings and click Save & schedule.' }

$scanPath = Join-Path $dir 'last-scan.json'
if (Test-Path $scanPath) {
  try {
    $snap = Get-Content $scanPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $lv.BeginUpdate()
    foreach ($row in @($snap.items)) {
      $it = New-Object Windows.Forms.ListViewItem([string]$row.name); [void]$it.SubItems.Add([string]$row.room); [void]$it.SubItems.Add([string]$row.state); [void]$it.SubItems.Add([string]$row.battery)
      $it.Tag = [string]$row.id; $it.Checked = ($script:excluded -contains [string]$row.id)
      if ($row.state -eq 'OFFLINE') { $it.ForeColor = [Drawing.Color]::Firebrick } elseif ($nudBat.Value -gt 0 -and "$($row.battery)" -match '^\d+' -and [int]$Matches[0] -lt $nudBat.Value) { $it.ForeColor = [Drawing.Color]::DarkOrange }
      [void]$lv.Items.Add($it)
    }
    $lv.EndUpdate()
    $script:sorter.Col = 2; $script:sorter.Order = 1; $lv.ListViewItemSorter = $script:sorter; $lv.Sort()
    $lblScan.Text = "Last scan: $($snap.date) - $(@($snap.items | Where-Object { $_.state -eq 'OFFLINE' }).Count) offline"
  } catch {}
}
# ---- actions ----
$btnBrowse.Add_Click({ $d = New-Object Windows.Forms.OpenFileDialog; $d.Filter = 'smartthings.exe|smartthings.exe|All files|*.*'; if ($d.ShowDialog() -eq 'OK') { $tbCli.Text = $d.FileName } })
$btnCheck.Add_Click({
  if (-not (Test-Path $tbCli.Text.Trim('"'))) { Msg 'smartthings.exe not found. Download it from https://github.com/SmartThingsCommunity/smartthings-cli/releases'; return }
  Set-Status 'Checking SmartThings login (a browser may open to sign in)...'
  $l = CliJson @('locations', '-j')
  if ($l) { Set-Status "Signed in. Location(s): $((@($l) | ForEach-Object { $_.name }) -join ', ')" } else { Set-Status 'Not signed in. Run smartthings.exe locations in a console once to sign in.' }
})
$btnDetect.Add_Click({
  $tok = $tbTgTok.Text.Trim(); if (-not $tok) { Msg 'Enter the bot token first.'; return }
  try {
    $u = Invoke-RestMethod "https://api.telegram.org/bot$tok/getUpdates"
    $chat = (@($u.result | Where-Object { $_.message }) | Select-Object -Last 1).message.chat.id
    if ($chat) { $tbTgChat.Text = [string]$chat; $chkTg.Checked = $true; Set-Status "Telegram chat detected: $chat" }
    else { Msg "No message found. Open your bot in Telegram, press Start (or send 'hi'), then click Detect chat again." }
  } catch { Msg "Telegram error: $($_.Exception.Message)`n`nIf this bot is also used by another service (webhook), enter the chat ID manually." }
})
$btnSounds.Add_Click({
  $tok = $tbPoTok.Text.Trim(); if (-not $tok) { Msg 'Enter the Pushover app token first.'; return }
  try {
    $s = Invoke-RestMethod "https://api.pushover.net/1/sounds.json?token=$tok"
    $cur = $cbSound.Text; $cbSound.Items.Clear(); [void]$cbSound.Items.Add('')
    foreach ($p in $s.sounds.PSObject.Properties) { [void]$cbSound.Items.Add($p.Name) }
    $cbSound.Text = $cur; Set-Status "Loaded $($cbSound.Items.Count - 1) sounds (including your custom ones)."
  } catch { Msg "Pushover error: $($_.Exception.Message)" }
})
$btnScan.Add_Click({
  $btnScan.Enabled = $false; $lv.Items.Clear(); Set-Status 'Reading devices and rooms...'
  $devs = CliJson @('devices', '-j')
  if (-not $devs) { Set-Status 'Could not read devices - check the CLI path and login.'; $btnScan.Enabled = $true; return }
  $devs = @($devs)
  $rooms = @{}
  foreach ($l in @(CliJson @('locations', '-j'))) { if ($l.locationId) { foreach ($r in @(CliJson @('locations:rooms', '-l', $l.locationId, '-j'))) { if ($r.roomId) { $rooms[[string]$r.roomId] = $r.name } } } }
  $rows = @($devs | ForEach-Object { [pscustomobject]@{ id = $_.deviceId; name = $(if ($_.label) { $_.label } else { $_.name }); room = [string]$rooms[[string]$_.roomId]; bat = [string](@($_.components | Where-Object { @($_.capabilities | ForEach-Object { $_.id }) -contains 'battery' }) | Select-Object -First 1).id } } | Sort-Object room, name)
  $batComp = @{}; foreach ($row in $rows) { if ($row.bat) { $batComp[[string]$row.id] = $row.bat } }
  $lv.BeginUpdate()
  foreach ($row in $rows) { $it = New-Object Windows.Forms.ListViewItem([string]$row.name); [void]$it.SubItems.Add($row.room); [void]$it.SubItems.Add('...'); [void]$it.SubItems.Add(''); $it.Tag = $row.id; $it.Checked = ($script:excluded -contains $row.id); [void]$lv.Items.Add($it) }
  $lv.EndUpdate()
  $prog.Maximum = [Math]::Max(1, $lv.Items.Count); $prog.Value = 0; $off = 0
  foreach ($it in @($lv.Items)) {
    if ($script:closing) { return }
    $h = CliJson @('devices:health', [string]$it.Tag, '-j')
    $st = if ($h -and $h.state) { [string]$h.state } else { '?' }
    $it.SubItems[2].Text = $st
    $bc = $batComp[[string]$it.Tag]
    if ($bc) {
      $s = CliJson @('devices:status', [string]$it.Tag, '-j'); $v = $null; try { $v = $s.components.($bc).battery.battery.value } catch {}
      if ($null -ne $v -and "$v" -ne '') { $it.SubItems[3].Text = "$([int]$v)%"; if ($st -ne 'OFFLINE' -and $nudBat.Value -gt 0 -and [int]$v -lt $nudBat.Value) { $it.ForeColor = [Drawing.Color]::DarkOrange } }
    }
    if ($st -eq 'OFFLINE') { $it.ForeColor = [Drawing.Color]::Firebrick; $off++ }
    $prog.Value++; $lblScan.Text = "$($prog.Value)/$($lv.Items.Count) checked, $off offline"
    [Windows.Forms.Application]::DoEvents()
  }
  $snap = [ordered]@{ date = (Get-Date -Format 'yyyy-MM-dd HH:mm'); items = @($lv.Items | ForEach-Object { [ordered]@{ id = [string]$_.Tag; name = $_.Text; room = $_.SubItems[1].Text; state = $_.SubItems[2].Text; battery = $_.SubItems[3].Text } }) }
  [IO.File]::WriteAllText($scanPath, ($snap | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))
  $script:sorter.Col = 2; $script:sorter.Order = 1; $lv.ListViewItemSorter = $script:sorter; $lv.Sort(); Set-Status "Scan done: $off offline. Tick devices to exclude, then click Save & schedule."
  $btnScan.Enabled = $true
})
function Save-All {
  $exe = $tbCli.Text.Trim('"')
  if (-not (Test-Path $exe)) { Msg 'smartthings.exe not found.'; return $false }
  if (-not $chkTg.Checked -and -not $chkPo.Checked -and -not $chkWa.Checked -and -not $chkGa.Checked -and -not $chkNt.Checked) { Msg 'Choose at least one: ntfy, Telegram, Pushover, WhatsApp or Green-API.'; return $false }
  if ($chkWa.Checked -and (-not $tbWaPhone.Text.Trim() -or -not $tbWaKey.Text.Trim())) { Msg 'WhatsApp needs your phone number and CallMeBot API key.'; return $false }
  if ($chkTg.Checked -and (-not $tbTgTok.Text.Trim() -or -not $tbTgChat.Text.Trim())) { Msg 'Telegram needs a bot token and a chat ID.'; return $false }
  if ($chkPo.Checked -and (-not $tbPoTok.Text.Trim() -or -not $tbPoKey.Text.Trim())) { Msg 'Pushover needs an app token and a user key.'; return $false }
  if ($lv.Items.Count -gt 0) { $script:excluded = @($lv.CheckedItems | ForEach-Object { [string]$_.Tag }) }
  $tg = $null; if ($chkTg.Checked) { $tg = [ordered]@{ token = $tbTgTok.Text.Trim(); chatId = $tbTgChat.Text.Trim() } }
  $po = $null; if ($chkPo.Checked) { $po = [ordered]@{ token = $tbPoTok.Text.Trim(); userKey = $tbPoKey.Text.Trim(); sound = $cbSound.Text.Trim() } }
  if ($chkGa.Checked -and (-not $tbGaId.Text.Trim() -or -not $tbGaTok.Text.Trim() -or -not $tbGaPhone.Text.Trim())) { Msg 'Green-API needs Instance, Token and Phone.'; return $false }
  if ($chkNt.Checked -and -not $tbNtTopic.Text.Trim()) { Msg 'ntfy needs a topic - click New topic.'; return $false }
  $nt = $null; if ($chkNt.Checked) { $nt = [ordered]@{ server = 'https://ntfy.sh'; topic = $tbNtTopic.Text.Trim() } }
  $ga = $null; if ($chkGa.Checked) { $ga = [ordered]@{ apiUrl = $tbGaUrl.Text.Trim(); idInstance = $tbGaId.Text.Trim(); token = $tbGaTok.Text.Trim(); phone = $tbGaPhone.Text.Trim() } }
  $wa = $null; if ($chkWa.Checked) { $wa = [ordered]@{ phone = $tbWaPhone.Text.Trim(); apiKey = $tbWaKey.Text.Trim() } }
  $new = [ordered]@{ cli = $exe; lang = $(if ($cbLang.SelectedIndex -eq 1) { 'en' } else { 'he' }); telegram = $tg; pushover = $po; whatsapp = $wa; greenapi = $ga; ntfy = $nt; battery = [int]$nudBat.Value; excluded = @($script:excluded) }
  [IO.File]::WriteAllText($cfgPath, ($new | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
  $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$report`""
  $trg = New-ScheduledTaskTrigger -Daily -At ([datetime]::Today.AddHours([int]$nud.Value))
  $sa = @{ StartWhenAvailable = $true; AllowStartIfOnBatteries = $true; DontStopIfGoingOnBatteries = $true; ExecutionTimeLimit = (New-TimeSpan -Minutes 30) }
  if ($chkWake.Checked) { $sa.WakeToRun = $true }
  $ts = New-ScheduledTaskSettingsSet @sa
  Register-ScheduledTask -TaskName $TASK -Action $act -Trigger $trg -Settings $ts -Force | Out-Null
  Set-Status "Saved. Daily report at $($nud.Value):00, $($script:excluded.Count) device(s) excluded."
  return $true
}
$btnWaHelp.Add_Click({ Msg "Free WhatsApp messages via CallMeBot (personal use):`n`n1. Open callmebot.com and follow the WhatsApp setup: add the CallMeBot number to your contacts and send it the activation message from WhatsApp.`n2. The bot replies with your API key (if not within 2 minutes, try again after 24 hours).`n3. Enter your phone number with country code (e.g. +972501234567) and the key here."; Start-Process 'https://www.callmebot.com' })
$btnTgHelp.Add_Click({ Msg "Free Telegram bot - 1 minute:`n`n1. In Telegram, open @BotFather (opening now) and send /newbot.`n2. Choose a name, then a username that ends with 'bot'.`n3. Copy the token BotFather sends you and paste it into Bot token.`n4. Open YOUR new bot, press Start (or send 'hi'), then click Detect chat.`n5. Tick Telegram and click Send test now."; Start-Process 'https://t.me/BotFather' })
$btnGaHelp.Add_Click({ Msg "WhatsApp via GREEN-API (free Developer plan):`n`n1. Sign up at console.green-api.com (opening now) and create an instance on the free Developer plan.`n2. Click QR and scan it with the SENDER WhatsApp: Settings > Linked devices > Link a device.`n   Use a second number (e.g. WhatsApp Business / spare SIM) - messages you send to yourself don't notify.`n3. Copy idInstance, apiTokenInstance and apiUrl into Instance, Token and URL.`n4. Put the RECEIVING number (with country code) in Phone.`n5. Tick Green-API and click Send test now."; Start-Process 'https://console.green-api.com' })
$btnNtNew.Add_Click({ $tbNtTopic.Text = 'st-offline-' + (-join ((48..57) + (97..122) | Get-Random -Count 16 | ForEach-Object { [char]$_ })); $chkNt.Checked = $true; Set-Status 'New private topic created - subscribe to it in the ntfy app.' })
$btnNtHelp.Add_Click({ Msg "Free push notifications with ntfy (no account needed):`n`n1. Install the ntfy app on your phone (Google Play / App Store) - opening ntfy.sh now.`n2. Click New topic here (or keep the existing one). Keep it secret - topic names are public.`n3. In the ntfy app tap + and subscribe to EXACTLY this topic name.`n4. Tick ntfy (free) and click Send test now."; Start-Process 'https://ntfy.sh' })
$btnSave.Add_Click({ [void](Save-All) })
$btnTest.Add_Click({
  if (-not (Save-All)) { return }
  Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$report`"", '-Force')
  Set-Status 'Test running in the background - the message arrives in a few minutes.'
})
$btnRemove.Add_Click({ Unregister-ScheduledTask -TaskName $TASK -Confirm:$false -ErrorAction SilentlyContinue; Set-Status 'Schedule removed. Settings are kept in config.json.' })
$btnLog.Add_Click({ if (Test-Path $log) { Start-Process notepad.exe $log } else { Msg 'No log yet.' } })
$form.Add_FormClosing({ $script:closing = $true })
$form.AutoScaleMode = 'None'; $form.Font = New-Object Drawing.Font('Segoe UI', [single](9 * $UI_SCALE)); $form.Scale((New-Object Drawing.SizeF($UI_SCALE, $UI_SCALE))); foreach ($col in $lv.Columns) { $col.Width = [int]($col.Width * $UI_SCALE) }
$form.TopMost = $true; $form.Add_Shown({ $form.Activate(); $form.TopMost = $false })
[void]$form.ShowDialog()