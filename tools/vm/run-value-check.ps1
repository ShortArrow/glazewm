# Starts the glazewm build in `<root>\after\` from a folder whose path has
# a space, with a chosen `GlazeWM` value in HKCU\...\Run, and logs that
# value before start and once glazewm has finished starting.
#
# -Stored self   the unquoted value an earlier version wrote for this exe.
# -Stored other  the unquoted value of another copy of glazewm.
# -Commit        the commit the build came from; logged with the exe hash.
param(
  [Parameter(Mandatory)][ValidateSet('self', 'other')][string]$Stored,
  [Parameter(Mandatory)][string]$Commit
)

$ErrorActionPreference = 'Continue'
$root = 'C:\glazewm-check'
$bin = Join-Path $root 'after dir'
$exe = Join-Path $bin 'glazewm.exe'
$cfg = Join-Path $root 'cfg\config.yaml'
$out = Join-Path $root "run-value-$Stored.txt"
$task = 'glazewm_run_value_check'
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$approvedKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'

function Write-Log($text) { Add-Content -Path $out -Value $text }
function Get-RunValue { (Get-ItemProperty $runKey -Name GlazeWM -ErrorAction SilentlyContinue).GlazeWM }

Set-Content -Path $out -Value "=== stored: $Stored  $(Get-Date -Format o)"
Get-Process glazewm -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 1

New-Item -ItemType Directory $bin -Force | Out-Null
Copy-Item (Join-Path $root 'after\glazewm.exe') $exe -Force
Write-Log "commit: $Commit"
Write-Log "exe sha256: $((Get-FileHash $exe).Hash)"

# The sample config with the zebar startup and shutdown commands emptied.
New-Item -ItemType Directory (Split-Path $cfg) -Force | Out-Null
$sample = Get-Content (Join-Path $root 'sample-config.yaml') -Raw
$user = $sample.Replace("startup_commands: ['shell-exec zebar']", "startup_commands: []").Replace("shutdown_commands: ['shell-exec taskkill /IM zebar.exe /F']", "shutdown_commands: []")
Set-Content -Path $cfg -Value $user -NoNewline

$storedExe = if ($Stored -eq 'self') { $exe } else { 'C:\other copy\glazewm.exe' }
Remove-ItemProperty $approvedKey -Name GlazeWM -ErrorAction SilentlyContinue
Set-ItemProperty $runKey -Name GlazeWM -Value "$storedExe "
Write-Log "Run value before start: [$(Get-RunValue)]"

$run = Join-Path $root 'run-value-check.cmd'
Set-Content -Path $run -Value "@`"$exe`" start --config=`"$cfg`""
$me = (query user | Select-String 'Active' | ForEach-Object { ($_ -split '\s+')[1].TrimStart('>') } | Select-Object -First 1)
schtasks /create /tn $task /tr $run /sc once /st 00:00 /it /ru $me /f | Out-Null
schtasks /run /tn $task | Out-Null

# The tray, which reads and rewrites the value, is set up some seconds
# after the process starts; wait for it rather than for a fixed time.
$deadline = (Get-Date).AddSeconds(90)
while ((Get-Date) -lt $deadline) {
  Start-Sleep 5
  $started = Get-Process glazewm -ErrorAction SilentlyContinue
  if ($started -and ((Get-Date) - $started[0].StartTime).TotalSeconds -ge 30) { break }
}
Write-Log "glazewm running: $([bool](Get-Process glazewm -ErrorAction SilentlyContinue))"
Write-Log "Run value after start: [$(Get-RunValue)]"

Get-Process glazewm -ErrorAction SilentlyContinue | Stop-Process -Force
schtasks /delete /tn $task /f | Out-Null
Get-Content $out
