# Prints the state left by reload-missing-config-check.ps1 in the guest.
$root = 'C:\glazewm-check'
$cfg = Join-Path $root 'cfg\config.yaml'
"config exists: $(Test-Path $cfg)"
if (Test-Path $cfg) { "config first line: $(Get-Content $cfg -TotalCount 1)" }
Get-ChildItem $root -Filter 'sub-*.txt' | ForEach-Object { "$($_.Name) bytes: $($_.Length)" }
Get-Process | Where-Object { $_.Name -like 'glazewm*' } | ForEach-Object { "process: $($_.Name) id=$($_.Id) session=$($_.SessionId)" }
$log = Get-ChildItem "$env:USERPROFILE\.glzr\glazewm" -Filter '*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
if ($log) { "log: $($log.FullName)"; Get-Content $log.FullName -Tail 15 }
