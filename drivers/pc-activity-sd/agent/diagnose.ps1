# PC Activity diagnostics - run in PowerShell, then paste the copied report in your message
& {
$out = New-Object System.Collections.Generic.List[string]
function Chk($ok, $msg) {
  $tag = if ($ok -eq $true) { '[OK]' } elseif ($ok -eq $false) { '[!!]' } else { '[--]' }
  $col = if ($ok -eq $true) { 'Green' } elseif ($ok -eq $false) { 'Red' } else { 'Gray' }
  $line = "$tag $msg"; $out.Add($line); Write-Host $line -ForegroundColor $col
}
$dir = "$env:LOCALAPPDATA\PCActivity"; $agent = "$dir\pc-activity-agent.ps1"; $log = "$dir\agent.log"
$out.Add("PC Activity diagnostics - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - PC $env:COMPUTERNAME")
$ex = Test-Path $agent
$ver = if ($ex) { (Select-String -Path $agent -Pattern "ver = '([^']+)'" | Select-Object -First 1).Matches.Groups[1].Value } else { '' }
Chk $ex "Agent file: $(if ($ex) { "found, v$ver" } else { 'MISSING - run the install line again' })"
$t = Get-ScheduledTask -TaskName 'PC Activity Agent' -ErrorAction SilentlyContinue
if ($t) { $i = $t | Get-ScheduledTaskInfo; $code = '0x{0:X}' -f $i.LastTaskResult; Chk ($code -in '0x0', '0x41301', '0x800710E0') "Startup task: $($t.State), last run $($i.LastRunTime), result $code" } else { Chk $false 'Startup task: MISSING - run the install line again' }
$p = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*pc-activity-agent*' }
Chk ([bool]$p) "Agent process: $(if ($p) { "running, PID $(@($p.ProcessId) -join ',')" } else { 'NOT running' })"
Chk ([bool](Get-NetTCPConnection -LocalPort 47812 -State Listen -ErrorAction SilentlyContinue)) 'TCP 47812 listening'
Chk ([bool](Get-NetUDPEndpoint -LocalPort 47811 -ErrorAction SilentlyContinue)) 'UDP 47811 open'
try { $r = Invoke-RestMethod 'http://127.0.0.1:47812/idle' -TimeoutSec 3; Chk $true "Local status: idle $($r.idle)s, PID $($r.pid), v$($r.ver)" } catch { Chk $false 'Local status: no reply' }
$fw = @(Get-NetFirewallRule -DisplayName 'PC Activity (UDP)', 'PC Activity (TCP)' -ErrorAction SilentlyContinue)
$fwOn = @($fw | Where-Object { $_.Enabled -eq 'True' }).Count
Chk ($fwOn -eq 2) "Windows firewall rules: $($fw.Count) found, $fwOn enabled"
$ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { "$($_.IPAddress)/$($_.PrefixLength) ($($_.InterfaceAlias))" }
Chk $null "PC IP: $($ips -join '; ')"
Chk $null "Network: $((Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name)=$($_.NetworkCategory)" }) -join '; ')"
Chk $null "Antivirus: $((Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | ForEach-Object displayName) -join ', ')"
if (Test-Path $log) {
  $hub = Select-String -Path $log -Pattern 'first status request from (\d+\.\d+\.\d+\.\d+)' | ForEach-Object { $_.Matches.Groups[1].Value } | Where-Object { $_ -ne '127.0.0.1' } | Select-Object -Last 1
  Chk ([bool]$hub) "Hub contact: $(if ($hub) { "yes, hub at $hub" } else { 'never - check same network / firewall / antivirus, then Scan nearby' })"
  $out.Add('--- last log lines ---'); Write-Host '--- last log lines ---'
  Get-Content $log -Tail 10 | ForEach-Object { $out.Add($_); Write-Host $_ }
} else { Chk $false 'Agent log: missing' }
try { ($out -join "`r`n") | Set-Clipboard; Write-Host "`nReport copied to clipboard - paste it in your message." -ForegroundColor Cyan } catch {}
}