<#
.SYNOPSIS
  Runs in the user's session. Times Alt+Shift+H/L moves under GlazeWM with a window that is hung by IsHungAppWindow, then restarts explorer and records how long GlazeWM's main thread takes to answer WM_NULL while the tray icon is rebuilt, then checks the keyboard hook still works.
#>
param([string] $Dir = 'C:\g3', [string] $Out = "$Dir\measure2.txt", [int] $TimeoutMs = 10000)
Add-Type -Path "$Dir\Win.cs"
function Write-Result([string] $Line) { Add-Content $Out $Line }
function Measure-Moves([string] $Label, [IntPtr] $Hwnd, [int] $Count) {
  $vals = for ($i = 0; $i -lt $Count; $i++) {
    $vk = if ($i % 2 -eq 0) { 0x48 } else { 0x4C }   # H, L
    [Win]::TimeMove($Hwnd, [uint16]$vk, $TimeoutMs)
    Start-Sleep -Milliseconds 400
  }
  Write-Result "$Label ms: $($vals -join ' ')"
}
function Wait-File([string] $Path) { $n = 0; while (-not (Test-Path $Path) -and $n -lt 100) { Start-Sleep -Milliseconds 200; $n++ } }

Set-Content $Out "start $(Get-Date -Format o)"
try {
  foreach ($n in 'target-a', 'target-b') {
    Remove-Item "$Dir\$n.hwnd" -ErrorAction SilentlyContinue
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File $Dir\Target-Window.ps1 -Name $n" | Out-Null
    Wait-File "$Dir\$n.hwnd"; Start-Sleep -Seconds 2
  }
  $h = [IntPtr][int64](Get-Content "$Dir\target-b.hwnd")
  [Win]::Focus($h) | Out-Null; Start-Sleep -Seconds 1
  Measure-Moves 'baseline' $h 4

  Remove-Item "$Dir\hung.hwnd" -ErrorAction SilentlyContinue
  Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File $Dir\Hung-Window.ps1" | Out-Null
  Wait-File "$Dir\hung.hwnd"; Start-Sleep -Seconds 10
  $hung = [IntPtr][int64](Get-Content "$Dir\hung.hwnd")
  Write-Result "IsHungAppWindow(hung-window): $([Win]::IsHungAppWindow($hung))  ping: $([Win]::Ping($hung, 1000))"
  [Win]::Focus($h) | Out-Null; Start-Sleep -Seconds 1
  Measure-Moves 'with-hung-window' $h 6
  Write-Result "IsHungAppWindow after moves: $([Win]::IsHungAppWindow($hung))"

  $wm = Get-Process glazewm* | Select-Object -First 1
  $wins = [Win]::WindowsOf($wm.Id)
  Write-Result "glazewm top-level windows: $($wins.Count)"
  Write-Result "ping before restart ms: $(($wins | ForEach-Object { [Win]::Ping($_, 5000) }) -join ' ')"
  Get-Process explorer | Stop-Process -Force
  $sw = [Diagnostics.Stopwatch]::StartNew(); $worst = 0; $samples = 0; $late = 0
  while ($sw.ElapsedMilliseconds -lt 25000) {
    foreach ($w in $wins) { $ms = [Win]::Ping($w, 5000); $samples++; if ($ms -lt 0) { $ms = 5000 }; if ($ms -gt $worst) { $worst = $ms }; if ($ms -ge 200) { $late++ } }
    Start-Sleep -Milliseconds 20
  }
  Write-Result "explorer restart: main-thread ping worst ms $worst, samples $samples, >=200ms $late"
  Write-Result "explorer running again: $(@(Get-Process explorer -ErrorAction SilentlyContinue).Count)"
  Start-Sleep -Seconds 3
  [Win]::Focus($h) | Out-Null; Start-Sleep -Seconds 1
  Measure-Moves 'after-explorer-restart' $h 4
  Write-Result "glazewm alive: $(@(Get-Process glazewm* -ErrorAction SilentlyContinue).Count)"
} catch { Write-Result "error: $_" } finally { Write-Result 'done' }
