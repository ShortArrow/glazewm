<#
.SYNOPSIS
  Starts GlazeWM and the two target windows in the user's session and leaves them running, for a screenshot from the host. Prints the handles and GlazeWM's window list over IPC.
#>
param([string] $Dir = 'C:\g3', [string] $User = 'User')
$ErrorActionPreference = 'Stop'
function Start-AsUser([string] $Name, [string] $Exe, [string] $Arguments) {
  $action = New-ScheduledTaskAction -Execute $Exe -Argument $Arguments
  $principal = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited
  Register-ScheduledTask -TaskName $Name -Action $action -Principal $principal -Force | Out-Null
  Start-ScheduledTask -TaskName $Name
}
Get-Process glazewm* -ErrorAction SilentlyContinue | Stop-Process -Force
Remove-Item "$HOME\.glzr\glazewm\config.yaml" -ErrorAction SilentlyContinue
Start-AsUser 'g3-glazewm' 'cmd.exe' "/c `"$Dir\glazewm.exe > $Dir\wm.log 2>&1`""
Start-Sleep -Seconds 10
foreach ($n in 'target-a', 'target-b') {
  Start-AsUser "g3-$n" 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -File $Dir\Target-Window.ps1 -Name $n"
  Start-Sleep -Seconds 4
}
"hwnds: $(Get-Content $Dir\target-a.hwnd) $(Get-Content $Dir\target-b.hwnd)"
$ws = New-Object System.Net.WebSockets.ClientWebSocket
$ws.ConnectAsync([uri]'ws://127.0.0.1:6123', [Threading.CancellationToken]::None).Wait()
function Send-Ipc([string] $m) {
  $b = [Text.Encoding]::UTF8.GetBytes($m)
  $ws.SendAsync([ArraySegment[byte]]::new($b), 'Text', $true, [Threading.CancellationToken]::None).Wait()
  $buf = New-Object byte[] 65536; $sb = [Text.StringBuilder]::new()
  do { $r = $ws.ReceiveAsync([ArraySegment[byte]]::new($buf), [Threading.CancellationToken]::None).Result; [void]$sb.Append([Text.Encoding]::UTF8.GetString($buf, 0, $r.Count)) } while (-not $r.EndOfMessage)
  $sb.ToString()
}
$w = Send-Ipc 'query windows' | ConvertFrom-Json
$w.data.windows | ForEach-Object { "window $($_.handle) $($_.title) state=$($_.state.type) x=$($_.x) w=$($_.width)" }
Get-Content "$Dir\wm.log" -Tail 8
