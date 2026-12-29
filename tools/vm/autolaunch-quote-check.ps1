# Puts an unquoted run-at-startup value for glazewm in HKCU\...\Run, starts
# one variant (before / after) from a folder whose path has a space, and
# records the value glazewm leaves. With -KeepRunning, glazewm stays up so
# the host can toggle the tray item.
param(
  [Parameter(Mandatory)][ValidateSet('before', 'after')][string]$Variant,
  [switch]$KeepRunning
)

$ErrorActionPreference = 'Continue'
$root = 'C:\glazewm-check'
$bin = Join-Path $root "$Variant dir"
$exe = Join-Path $bin 'glazewm.exe'
$cfg = Join-Path $root 'cfg\config.yaml'
$out = Join-Path $root "autolaunch-$Variant.txt"
$task = 'glazewm_autolaunch_check'
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$approvedKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'

function Write-Log($text) { Add-Content -Path $out -Value $text }
function Get-RunValue { (Get-ItemProperty $runKey -Name GlazeWM -ErrorAction SilentlyContinue).GlazeWM }

Set-Content -Path $out -Value "=== variant: $Variant  $(Get-Date -Format o)"
Get-Process glazewm -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 1

# scp drops the build in `<variant>\`; run it from a path with a space.
New-Item -ItemType Directory $bin -Force | Out-Null
Copy-Item (Join-Path $root "$Variant\glazewm.exe") $exe -Force

# The user config: the sample with startup and shutdown commands emptied
# (the sample's `shell-exec zebar` blocks the WM with a modal dialog).
New-Item -ItemType Directory (Split-Path $cfg) -Force | Out-Null
$sample = Get-Content (Join-Path $root 'sample-config.yaml') -Raw
$user = $sample.Replace("startup_commands: ['shell-exec zebar']", "startup_commands: []").Replace("shutdown_commands: ['shell-exec taskkill /IM zebar.exe /F']", "shutdown_commands: []")
Set-Content -Path $cfg -Value $user -NoNewline

# The value an earlier version writes: the path unquoted, then a space.
Remove-ItemProperty $approvedKey -Name GlazeWM -ErrorAction SilentlyContinue
Set-ItemProperty $runKey -Name GlazeWM -Value "$exe "
Write-Log "Run value before start: [$(Get-RunValue)]"

$run = Join-Path $root 'run-autolaunch.cmd'
Set-Content -Path $run -Value "@`"$exe`" start --config=`"$cfg`""
$me = (query user | Select-String 'Active' | ForEach-Object { ($_ -split '\s+')[1].TrimStart('>') } | Select-Object -First 1)
schtasks /create /tn $task /tr $run /sc once /st 00:00 /it /ru $me /f | Out-Null
schtasks /run /tn $task | Out-Null
Start-Sleep 8
Write-Log "glazewm running after start: $([bool](Get-Process glazewm -ErrorAction SilentlyContinue))"
Write-Log "Run value after start: [$(Get-RunValue)]"

if (-not $KeepRunning) {
  Get-Process glazewm -ErrorAction SilentlyContinue | Stop-Process -Force
}
schtasks /delete /tn $task /f | Out-Null
Get-Content $out
