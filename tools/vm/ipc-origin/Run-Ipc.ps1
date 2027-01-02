<#
.SYNOPSIS
  Starts one GlazeWM build, a Zebar widget that shows workspaces, and a local page in Edge that sends "query monitors" to the IPC, then prints what GlazeWM logged about IPC connections.
.PARAMETER Which
  main or pr: which glazewm-<Which>.exe in C:\g2 to run.
#>
param([Parameter(Mandatory)] [ValidateSet('main', 'pr')] [string] $Which, [string] $User = 'User')
$ErrorActionPreference = 'Stop'
$g = 'C:\g2'
Get-Process glazewm*, zebar, msedge -ErrorAction SilentlyContinue | Stop-Process -Force
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*serve.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Start-Sleep -Seconds 2

$exe = "$g\glazewm-$Which.exe"
"glazewm=$Which sha256=$((Get-FileHash $exe).Hash.Substring(0,12))"
$log = "$g\wm-$Which.log"
function Start-AsUser([string] $Name, [string] $Exe, [string] $Arguments) {
  $action = if ($Arguments) { New-ScheduledTaskAction -Execute $Exe -Argument $Arguments } else { New-ScheduledTaskAction -Execute $Exe }
  $principal = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited
  Register-ScheduledTask -TaskName $Name -Action $action -Principal $principal -Force | Out-Null
  Start-ScheduledTask -TaskName $Name
}
Start-AsUser 'g2-glazewm' 'cmd.exe' "/c `"`"$exe`" > `"$log`" 2>&1`""
Start-Sleep -Seconds 12
"port 6123 listening: $(@(Get-NetTCPConnection -LocalPort 6123 -State Listen -ErrorAction SilentlyContinue).Count)"

$pack = "$HOME\.glzr\zebar\ipc-ws"
New-Item -ItemType Directory -Force $pack | Out-Null
Copy-Item "$g\zebar.js" "$pack\zebar.js"
Copy-Item "$g\widget.html" "$pack\index.html"
[ordered]@{ name = 'ipc-ws'; version = '0.0.0'; description = ''; tags = @(); previewImages = @(); repositoryUrl = ''
  widgets = @([ordered]@{ name = 'main'; htmlPath = 'index.html'; includeFiles = @('**'); zOrder = 'top_most'; shownInTaskbar = $false; focused = $false; resizable = $false; transparent = $false
    privileges = @{ shellCommands = @() }
    presets = @([ordered]@{ name = 'default'; anchor = 'top_left'; offsetX = '0px'; offsetY = '0px'; width = '100%'; height = '80px'; monitorSelection = [ordered]@{ type = 'all' } }) }) } |
  ConvertTo-Json -Depth 9 | Set-Content "$pack\zpack.json" -Encoding ascii
@{ startupConfigs = @(@{ pack = 'ipc-ws'; widget = 'main'; preset = 'default' }) } | ConvertTo-Json -Depth 4 | Set-Content "$HOME\.glzr\zebar\settings.json" -Encoding ascii
Start-ScheduledTask -TaskName 'start-app-under-test'

Start-AsUser 'g2-serve' 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File $g\serve.ps1"
Start-Sleep -Seconds 3
Start-AsUser 'g2-edge' 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe' '--no-first-run --new-window http://localhost:8080/'
Start-Sleep -Seconds 80
"processes: $((Get-Process glazewm*, zebar, msedge -ErrorAction SilentlyContinue | Group-Object Name | ForEach-Object { "$($_.Name) x$($_.Count)" }) -join ', ')"
"--- glazewm log lines about IPC"
Get-Content $log -ErrorAction SilentlyContinue | Select-String -Pattern 'IPC|origin|Origin' | ForEach-Object { $_.Line }
