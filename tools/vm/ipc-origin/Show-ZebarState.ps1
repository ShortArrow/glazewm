<#
.SYNOPSIS
  Prints the tail of Zebar's output log, the Zebar config folder and its settings.json in the guest.
#>
param([string] $AppLog = 'C:\z6\app.log', [string] $ConfigDir = "$HOME\.glzr\zebar")
"--- app log"
Get-Content $AppLog -Tail 30 -ErrorAction SilentlyContinue
"--- config dir"
Get-ChildItem $ConfigDir -ErrorAction SilentlyContinue | ForEach-Object Name
"--- settings.json"
Get-Content "$ConfigDir\settings.json" -ErrorAction SilentlyContinue
