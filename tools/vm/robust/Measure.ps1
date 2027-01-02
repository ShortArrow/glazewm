<#
.SYNOPSIS
  Runs in the signed-in user's session. Times how long Alt+Shift+H/L takes to move the foreground Notepad window under GlazeWM: with nothing wrong, with a window that stops answering, and with explorer suspended.
.PARAMETER Out
  File the results are appended to; a line "done" is written last.
#>
param([string] $Dir = 'C:\g3', [int] $Moves = 8, [int] $TimeoutMs = 20000, [string] $Out = "$Dir\measure.txt", [switch] $BaselineOnly)
Add-Type -Path "$Dir\Win.cs"
function Write-Result([string] $Line) { Add-Content $Out $Line }
function Measure-Moves([string] $Label, [IntPtr] $Hwnd, [int] $Count) {
  $vals = for ($i = 0; $i -lt $Count; $i++) {
    $vk = if ($i % 2 -eq 0) { 0x4C } else { 0x48 }   # L, H
    [Win]::TimeMove($Hwnd, [uint16]$vk, $TimeoutMs)
    Start-Sleep -Milliseconds 400
  }
  Write-Result "$Label ms: $($vals -join ' ')"
}

Set-Content $Out "start $(Get-Date -Format o)"
try {
  foreach ($n in 'target-a', 'target-b') {
    Remove-Item "$Dir\$n.hwnd" -ErrorAction SilentlyContinue
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File $Dir\Target-Window.ps1 -Name $n" | Out-Null
    while (-not (Test-Path "$Dir\$n.hwnd")) { Start-Sleep -Milliseconds 200 }
    Start-Sleep -Seconds 2
  }
  $h = [IntPtr][int64](Get-Content "$Dir\target-b.hwnd")
  [Win]::Focus($h) | Out-Null; Start-Sleep -Seconds 1
  Write-Result "foreground is target-b: $([Win]::GetForegroundWindow() -eq $h)"
  Measure-Moves 'baseline' $h $Moves
  if ($BaselineOnly) { return }

  $hung = Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Normal -File $Dir\Hung-Window.ps1" -PassThru
  Start-Sleep -Seconds 8
  $hw = Get-Process -Id $hung.Id -ErrorAction SilentlyContinue
  Write-Result "hung window responding: $($hw.Responding)"
  [Win]::Focus($h) | Out-Null; Start-Sleep -Seconds 1; Write-Result "foreground is target-b: $([Win]::GetForegroundWindow() -eq $h)"
  Measure-Moves 'hung-window' $h $Moves

  $exp = Get-Process explorer | Select-Object -First 1
  [Win]::Focus($h) | Out-Null; Start-Sleep -Seconds 1; Write-Result "foreground is target-b: $([Win]::GetForegroundWindow() -eq $h)"
  Write-Result "suspend explorer pid $($exp.Id): $([Win]::Suspend($exp.Id))"
  try { Measure-Moves 'explorer-suspended' $h 4 }
  finally { Write-Result "resume explorer: $([Win]::Resume($exp.Id))" }
  Start-Sleep -Seconds 3
  Measure-Moves 'after-resume' $h 4
  Write-Result "glazewm alive: $(@(Get-Process glazewm* -ErrorAction SilentlyContinue).Count)"
} catch {
  Write-Result "error: $_"
} finally {
  Write-Result 'done'
}
