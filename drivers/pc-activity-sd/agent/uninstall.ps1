# PC Activity agent uninstaller - run in PowerShell as Administrator
& {
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*pc-activity-agent*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Unregister-ScheduledTask -TaskName 'PC Activity Agent' -Confirm:$false -ErrorAction SilentlyContinue
Remove-NetFirewallRule -DisplayName 'PC Activity (UDP)', 'PC Activity (TCP)' -ErrorAction SilentlyContinue
Remove-Item "$env:LOCALAPPDATA\PCActivity" -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'PC Activity agent removed. Delete the device from the SmartThings app.' -ForegroundColor Green
}