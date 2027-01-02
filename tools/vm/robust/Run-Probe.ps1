<#
.SYNOPSIS
  Entry point run over ssh: starts glazewm-fix.exe with the normal config and runs Probe-Hung.ps1 in the user's session, then prints its result.
#>
param([string] $Dir = 'C:\g3', [string] $User = 'User')
$ErrorActionPreference = 'Stop'
function Start-AsUser([string] $Name, [string] $Exe, [string] $Arguments) {
  $action = if ($Arguments) { New-ScheduledTaskAction -Execute $Exe -Argument $Arguments } else { New-ScheduledTaskAction -Execute $Exe }
  $principal = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited
  Register-ScheduledTask -TaskName $Name -Action $action -Principal $principal -Force | Out-Null
  Start-ScheduledTask -TaskName $Name
}
Get-Process glazewm* -ErrorAction SilentlyContinue | Stop-Process -Force
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'Hung-Window|Target-Window|Measure2?\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
$cfgDir = "$HOME\.glzr\glazewm"; New-Item -ItemType Directory -Force $cfgDir | Out-Null
Copy-Item "$Dir\config.yaml" "$cfgDir\config.yaml" -Force
Start-AsUser 'g3-glazewm' 'cmd.exe' "/c `"$Dir\glazewm-fix.exe > $Dir\wm-probe.log 2>&1`""
Start-Sleep -Seconds 10
Remove-Item "$Dir\probe.txt" -ErrorAction SilentlyContinue
Start-AsUser 'g3-probe' 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File $Dir\Probe-Hung.ps1"
$sw = [Diagnostics.Stopwatch]::StartNew()
while ($sw.Elapsed.TotalSeconds -lt 300) { if ((Test-Path "$Dir\probe.txt") -and ((Get-Content "$Dir\probe.txt" -Tail 1) -eq 'done')) { break }; Start-Sleep -Seconds 2 }
Get-Content "$Dir\probe.txt" -ErrorAction SilentlyContinue
'--- glazewm log (last 25 lines, ANSI stripped)'
Get-Content "$Dir\wm-probe.log" -Tail 25 | ForEach-Object { $_ -replace "`e\[[0-9;]*m", '' }
