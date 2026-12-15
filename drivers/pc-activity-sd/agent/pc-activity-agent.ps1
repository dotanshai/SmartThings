# PC Activity agent for SmartThings "PC Activity SD" driver - https://github.com/dotanshai/SmartThings
$ver = '1.2'; $port = 47812; $discPort = 47811
$log = Join-Path $PSScriptRoot 'agent.log'
function Log($m) { try { if ((Test-Path $log) -and (Get-Item $log).Length -gt 1MB) { Remove-Item $log -Force }; Add-Content -Path $log -Value ("{0}  {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) } catch {} }
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class Idle { [StructLayout(LayoutKind.Sequential)] struct LII { public uint cbSize; public uint dwTime; } [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LII p); public static uint Seconds(){ LII l = new LII(); l.cbSize = (uint)Marshal.SizeOf(l); GetLastInputInfo(ref l); return unchecked((uint)Environment.TickCount - l.dwTime) / 1000; } }'
$id   = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Cryptography').MachineGuid
$name = $env:COMPUTERNAME
try {
  $udp = New-Object System.Net.Sockets.UdpClient($discPort)
  $tcp = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $port); $tcp.Start()
} catch { Log "ERROR opening ports: $($_.Exception.Message)"; exit 1 }
Log "agent $ver started, PID $PID, PC $name, ports UDP $discPort / TCP $port"
$seen = @{}; $count = 0; $lastSummary = Get-Date
while ($true) {
  try {
    while ($udp.Available -gt 0) {
      $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
      $bytes = $udp.Receive([ref]$ep)
      if ([Text.Encoding]::ASCII.GetString($bytes) -eq 'PCACTIVITY_DISCOVER') {
        $r = [Text.Encoding]::UTF8.GetBytes((@{ id = $id; name = $name; port = $port } | ConvertTo-Json -Compress))
        [void]$udp.Send($r, $r.Length, $ep)
        Log "discovery request from $($ep.Address) - replied"
      }
    }
    while ($tcp.Pending()) {
      $cl = $tcp.AcceptTcpClient(); $cl.ReceiveTimeout = 2000
      $from = $cl.Client.RemoteEndPoint.Address.ToString()
      try {
        $s = $cl.GetStream(); $buf = New-Object byte[] 1024; [void]$s.Read($buf, 0, 1024)
        $idle = [int][Idle]::Seconds()
        $body = @{ id = $id; name = $name; idle = $idle; pid = $PID; ver = $ver; lastInput = (Get-Date).AddSeconds(-$idle).ToString('HH:mm'); now = (Get-Date).ToString('HH:mm:ss') } | ConvertTo-Json -Compress
        $resp = "HTTP/1.0 200 OK`r`nContent-Type: application/json`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n$body"
        $b = [Text.Encoding]::ASCII.GetBytes($resp); $s.Write($b, 0, $b.Length); $s.Flush()
        $count++
        if (-not $seen.ContainsKey($from)) { $seen[$from] = $true; Log "first status request from $from - idle ${idle}s" }
      } catch { Log "request error from ${from}: $($_.Exception.Message)" } finally { $cl.Close() }
    }
    if (((Get-Date) - $lastSummary).TotalMinutes -ge 10) {
      Log ("alive: {0} status requests in last 10 min, idle now {1}s" -f $count, [Idle]::Seconds())
      $count = 0; $lastSummary = Get-Date
    }
  } catch { Log "loop error: $($_.Exception.Message)" }
  Start-Sleep -Milliseconds 200
}