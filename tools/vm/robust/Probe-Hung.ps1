<#
.SYNOPSIS
  Runs in the user's session with GlazeWM already running. Shows a hung window, then times IPC replies and one key move of target-b, to tell whether GlazeWM's WM thread is blocked or only the move is lost.
#>
param([string] $Dir = 'C:\g3', [string] $Out = "$Dir\probe.txt")
Add-Type -Path "$Dir\Win.cs"
function Write-Result([string] $Line) { Add-Content $Out $Line }
function Send-Ipc([string] $m, [int] $TimeoutMs) {
  $ws = New-Object System.Net.WebSockets.ClientWebSocket
  $sw = [Diagnostics.Stopwatch]::StartNew()
  try {
    if (-not $ws.ConnectAsync([uri]'ws://127.0.0.1:6123', [Threading.CancellationToken]::None).Wait($TimeoutMs)) { return "connect timeout" }
    $b = [Text.Encoding]::UTF8.GetBytes($m)
    $ws.SendAsync([ArraySegment[byte]]::new($b), 'Text', $true, [Threading.CancellationToken]::None).Wait() | Out-Null
    $buf = New-Object byte[] 65536
    $t = $ws.ReceiveAsync([ArraySegment[byte]]::new($buf), [Threading.CancellationToken]::None)
    if (-not $t.Wait($TimeoutMs)) { return "no reply in $TimeoutMs ms" }
    "reply in $($sw.ElapsedMilliseconds) ms: $([Text.Encoding]::UTF8.GetString($buf, 0, [Math]::Min($t.Result.Count, 160)))"
  } finally { $ws.Dispose() }
}
Set-Content $Out "start $(Get-Date -Format o)"
try {
  foreach ($n in 'target-a', 'target-b') {
    Remove-Item "$Dir\$n.hwnd" -ErrorAction SilentlyContinue
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File $Dir\Target-Window.ps1 -Name $n" | Out-Null
    $k = 0; while (-not (Test-Path "$Dir\$n.hwnd") -and $k -lt 100) { Start-Sleep -Milliseconds 200; $k++ }; Start-Sleep -Seconds 2
  }
  $h = [IntPtr][int64](Get-Content "$Dir\target-b.hwnd")
  Write-Result "before hung: $(Send-Ipc 'query focused' 5000)"
  Remove-Item "$Dir\hung.hwnd" -ErrorAction SilentlyContinue
  Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File $Dir\Hung-Window.ps1 -Seconds 90" | Out-Null
  $k = 0; while (-not (Test-Path "$Dir\hung.hwnd") -and $k -lt 100) { Start-Sleep -Milliseconds 200; $k++ }
  Start-Sleep -Seconds 10
  $hung = [IntPtr][int64](Get-Content "$Dir\hung.hwnd")
  Write-Result "IsHungAppWindow: $([Win]::IsHungAppWindow($hung)); foreground is hung: $([Win]::GetForegroundWindow() -eq $hung)"
  Write-Result "while hung, no key yet: $(Send-Ipc 'query focused' 5000)"
  [Win]::Focus($h) | Out-Null; Start-Sleep -Seconds 1
  Write-Result "foreground is target-b: $([Win]::GetForegroundWindow() -eq $h)"
  Write-Result "while hung, after focus: $(Send-Ipc 'query focused' 5000)"
  Write-Result "move ms: $([Win]::TimeMove($h, [uint16]0x48, 5000))"
  Write-Result "while hung, after key: $(Send-Ipc 'query focused' 5000)"
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ([Win]::IsHungAppWindow($hung) -and $sw.Elapsed.TotalSeconds -lt 120) { Start-Sleep -Milliseconds 500 }
  Start-Sleep -Seconds 2
  Write-Result "after hung window recovered: $(Send-Ipc 'query focused' 5000)"
} catch { Write-Result "error: $_" } finally { Write-Result 'done' }
