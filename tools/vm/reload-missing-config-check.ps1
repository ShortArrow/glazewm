# Runs one variant of glazewm (before / after) in the logged-on user's
# session, deletes its config file, reloads, and records what happened.
# With -KeepRunning, glazewm is left running so the host can press keys.
param(
  [Parameter(Mandatory)][ValidateSet('before', 'after')][string]$Variant,
  [switch]$KeepRunning
)

$ErrorActionPreference = 'Continue'
$root = 'C:\glazewm-check'
$bin = Join-Path $root $Variant
$cfgDir = Join-Path $root 'cfg'
$cfg = Join-Path $cfgDir 'config.yaml'
$out = Join-Path $root "result-$Variant.txt"
$task = 'glazewm_reload_check'

function Log($text) { Add-Content -Path $out -Value $text }

Set-Content -Path $out -Value "=== variant: $Variant  $(Get-Date -Format o)"
Get-Process glazewm -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 1

# The user's own config: the sample with one keybinding changed and a marker.
Remove-Item $cfgDir -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory $cfgDir | Out-Null
$sample = Get-Content (Join-Path $root 'sample-config.yaml') -Raw
# Startup and shutdown commands are emptied: the sample's `shell-exec zebar`
# shows a modal "cannot find" dialog in a guest without Zebar, which blocks
# the WM before it handles IPC.
$user = "# USER CONFIG MARKER`n" + $sample.Replace("bindings: ['alt+shift+e']", "bindings: ['alt+shift+x']").Replace("startup_commands: ['shell-exec zebar']", "startup_commands: []").Replace("shutdown_commands: ['shell-exec taskkill /IM zebar.exe /F']", "shutdown_commands: []")
Set-Content -Path $cfg -Value $user -NoNewline

# Start glazewm in the interactive session through a scheduled task.
$run = Join-Path $root 'run.cmd'
Set-Content -Path $run -Value "@`"$bin\glazewm.exe`" start --config=`"$cfg`""
$me = (query user | Select-String 'Active' | ForEach-Object { ($_ -split '\s+')[1].TrimStart('>') } | Select-Object -First 1)
schtasks /create /tn $task /tr $run /sc once /st 00:00 /it /ru $me /f | Out-Null
schtasks /run /tn $task | Out-Null
Start-Sleep 8
Log "glazewm running after start: $([bool](Get-Process glazewm -ErrorAction SilentlyContinue))"

function Log-Listing($label) {
  Log "--- $cfgDir listing $label"
  $items = Get-ChildItem $cfgDir -Force | ForEach-Object { "$($_.Name)  $($_.Length) bytes  $($_.LastWriteTime.ToString('o'))" }
  if ($items) { $items | ForEach-Object { Log $_ } } else { Log '(empty)' }
}

Log-Listing 'with the user config'
Remove-Item $cfg -Force
Log "config exists before reload: $(Test-Path $cfg)"
Log-Listing 'before reload (file deleted)'

$reloadOut = Join-Path $root "reload-$Variant.txt"
$reloadProc = Start-Process (Join-Path $bin 'glazewm-cli.exe') -ArgumentList 'command', 'wm-reload-config' -RedirectStandardOutput $reloadOut -RedirectStandardError "$reloadOut.err" -PassThru -WindowStyle Hidden
if (-not $reloadProc.WaitForExit(20000)) { $reloadProc.Kill(); Log 'reload: no answer within 20 s' }
else { Log "reload exit code: $($reloadProc.ExitCode)" }
Log "reload output: $((Get-Content $reloadOut, "$reloadOut.err" -ErrorAction SilentlyContinue) -join ' | ')"
Start-Sleep 3

Log "config exists after reload: $(Test-Path $cfg)"
Log-Listing 'after reload'
if (Test-Path $cfg) {
  $text = Get-Content $cfg -Raw
  Log "config written equals sample: $($text -eq $sample)"
  Log "config keeps user marker: $($text.Contains('USER CONFIG MARKER'))"
}

Log "glazewm still running: $([bool](Get-Process glazewm -ErrorAction SilentlyContinue))"

if (-not $KeepRunning) {
  Get-Process glazewm -ErrorAction SilentlyContinue | Stop-Process -Force
}
schtasks /delete /tn $task /f | Out-Null
Get-Content $out
