<#
.SYNOPSIS
  Entry point run over ssh. Starts GlazeWM in the user's session, runs Measure.ps1 there (baseline, a window that stops answering, explorer suspended), then starts GlazeWM again with a border colour of "#fff" and reports what is left: the process, whether keys still move windows, errors.log and the Application event log.
#>
param([string] $Dir = 'C:\g3', [string] $User = 'User')
$ErrorActionPreference = 'Stop'
$exe = "$Dir\glazewm.exe"
"glazewm sha256=$((Get-FileHash $exe).Hash)"
$cfgDir = "$HOME\.glzr\glazewm"

function Start-AsUser([string] $Name, [string] $Exe, [string] $Arguments) {
  $action = if ($Arguments) { New-ScheduledTaskAction -Execute $Exe -Argument $Arguments } else { New-ScheduledTaskAction -Execute $Exe }
  $principal = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited
  Register-ScheduledTask -TaskName $Name -Action $action -Principal $principal -Force | Out-Null
  Start-ScheduledTask -TaskName $Name
}
function Stop-All { Get-Process glazewm* -ErrorAction SilentlyContinue | Stop-Process -Force; Stop-ScheduledTask -TaskName 'g3-measure' -ErrorAction SilentlyContinue
  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'Hung-Window|Target-Window|Measure' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force } }
function Wait-Done([string] $File, [int] $Seconds) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.Elapsed.TotalSeconds -lt $Seconds) { if ((Test-Path $File) -and ((Get-Content $File -Tail 1) -eq 'done')) { return }; Start-Sleep -Seconds 2 }
  "timed out after $Seconds s waiting for $File"
}
function Start-Measure([string] $Out, [string] $Extra) {
  Remove-Item $Out -ErrorAction SilentlyContinue
  Start-AsUser 'g3-measure' 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File $Dir\Measure.ps1 -Out $Out $Extra"
}

Stop-All; Start-Sleep -Seconds 2
New-Item -ItemType Directory -Force $cfgDir | Out-Null
Copy-Item "$Dir\config.yaml" "$cfgDir\config.yaml" -Force
$t0 = Get-Date
Start-AsUser 'g3-glazewm' $exe ''
Start-Sleep -Seconds 10
"== run 1: normal config; glazewm processes: $(@(Get-Process glazewm* -ErrorAction SilentlyContinue).Count)"
Start-Measure "$Dir\measure.txt" ''
Wait-Done "$Dir\measure.txt" 420
Get-Content "$Dir\measure.txt" -ErrorAction SilentlyContinue
Stop-All; Start-Sleep -Seconds 2

"== run 2: border colour '#fff'"
$cfg = "$cfgDir\config.yaml"
$text = Get-Content $cfg -Raw
$rx = [regex] "color: '#[0-9a-fA-F]{6,8}'"
"config colour lines before: $($rx.Matches($text).Count)"
Set-Content $cfg ($rx.Replace($text, "color: '#fff'", 1)) -NoNewline
Select-String -Path $cfg -Pattern "#fff'" | ForEach-Object { "  $($_.LineNumber): $($_.Line.Trim())" }
$errLog = "$cfgDir\errors.log"
$errBefore = if (Test-Path $errLog) { (Get-Item $errLog).Length } else { 0 }
$t1 = Get-Date
Start-AsUser 'g3-glazewm' $exe ''
Start-Sleep -Seconds 15
"glazewm processes 15 s after start: $(@(Get-Process glazewm* -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name) pid $($_.Id) threads $($_.Threads.Count)" }) -join '; ')"
"port 6123 listening: $(@(Get-NetTCPConnection -LocalPort 6123 -State Listen -ErrorAction SilentlyContinue).Count)"
Start-Measure "$Dir\measure-crash.txt" '-BaselineOnly -Moves 2 -TimeoutMs 5000'
Wait-Done "$Dir\measure-crash.txt" 120
Get-Content "$Dir\measure-crash.txt" -ErrorAction SilentlyContinue
"errors.log bytes before $errBefore, after $(if (Test-Path $errLog) { (Get-Item $errLog).Length } else { 'missing' })"
if (Test-Path $errLog) { Get-Content $errLog -Tail 5 | ForEach-Object { "  errors.log: $_" } }
"files in $cfgDir changed since run 2 start:"
Get-ChildItem $cfgDir -Recurse -File | Where-Object { $_.LastWriteTime -gt $t1 } | ForEach-Object { "  $($_.FullName) $($_.Length)" }
"Application event log since run 1 (glazewm or WER):"
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $t0 } -ErrorAction SilentlyContinue |
  Where-Object { $_.Message -match 'glazewm' } | ForEach-Object { "  $($_.TimeCreated.ToString('HH:mm:ss')) $($_.ProviderName) $($_.Id): $(($_.Message -split "`n")[0..2] -join ' | ')" }
Stop-All
'g3-glazewm', 'g3-measure' | ForEach-Object { Unregister-ScheduledTask -TaskName $_ -Confirm:$false -ErrorAction SilentlyContinue }
'run finished'
