<#
.SYNOPSIS
  Prints the result of Probe-Hung.ps1 and the last lines of GlazeWM's log from that run.
#>
param([string] $Dir = 'C:\g3')
Get-Content "$Dir\probe.txt" -ErrorAction SilentlyContinue
'--- glazewm log (last 25 lines, ANSI stripped)'
Get-Content "$Dir\wm-probe.log" -Tail 25 -ErrorAction SilentlyContinue | ForEach-Object { $_ -replace "`e\[[0-9;]*m", '' }
