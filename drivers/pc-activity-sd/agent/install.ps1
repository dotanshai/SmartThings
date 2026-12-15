# PC Activity agent installer - run in PowerShell as Administrator:
#   irm https://raw.githubusercontent.com/dotanshai/SmartThings/main/drivers/pc-activity-sd/agent/install.ps1 | iex
& {
$raw = 'https://raw.githubusercontent.com/dotanshai/SmartThings/main/drivers/pc-activity-sd/agent'
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Write-Host 'Please open PowerShell as Administrator and paste the command again.' -ForegroundColor Red; return }
$dir = "$env:LOCALAPPDATA\PCActivity"
New-Item -ItemType Directory -Force $dir | Out-Null
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*pc-activity-agent*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Write-Host 'Downloading agent...'
try { Invoke-WebRequest "$raw/pc-activity-agent.ps1" -OutFile "$dir\pc-activity-agent.ps1" -UseBasicParsing } catch { Write-Host "Download failed: $($_.Exception.Message)" -ForegroundColor Red; return }
Unblock-File "$dir\pc-activity-agent.ps1"
Write-Host 'Adding firewall rules (local network only)...'
Remove-NetFirewallRule -DisplayName 'PC Activity (UDP)', 'PC Activity (TCP)' -ErrorAction SilentlyContinue
New-NetFirewallRule -DisplayName 'PC Activity (UDP)' -Direction Inbound -Protocol UDP -LocalPort 47811 -RemoteAddress LocalSubnet -Action Allow -Profile Any | Out-Null
New-NetFirewallRule -DisplayName 'PC Activity (TCP)' -Direction Inbound -Protocol TCP -LocalPort 47812 -RemoteAddress LocalSubnet -Action Allow -Profile Any | Out-Null
Write-Host 'Creating hidden startup task...'
$act = New-ScheduledTaskAction -Execute "$env:WINDIR\System32\conhost.exe" -Argument "--headless `"$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe`" -NoProfile -ExecutionPolicy Bypass -File `"$dir\pc-activity-agent.ps1`"" -WorkingDirectory $dir
$trg = @((New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME), (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5))); $trg[0].Delay = 'PT30S'
$prn = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive
$set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -StartWhenAvailable
Register-ScheduledTask -TaskName 'PC Activity Agent' -Action $act -Trigger $trg -Principal $prn -Settings $set -Force | Out-Null
Start-ScheduledTask -TaskName 'PC Activity Agent'
Start-Sleep 5
try {
  $r = Invoke-RestMethod 'http://127.0.0.1:47812/idle' -TimeoutSec 3
  Write-Host "`nPC Activity agent $($r.ver) is running (PC $($r.name), PID $($r.pid))" -ForegroundColor Green
  Write-Host 'Next: SmartThings app > + > Add device > Scan nearby'
} catch {
  Write-Host "`nAgent is NOT responding. If your antivirus blocked it, allow it and run this command again." -ForegroundColor Red
}
}