<#
.SYNOPSIS
  Entry point run over ssh.
  1. glazewm-fix.exe with a normal config: Measure2.ps1 (hung window checked with IsHungAppWindow; explorer restart against the main thread).
  2. glazewm-hookonly.exe (panic hook, old colour parser) with border colour '#fff': what is left after the panic.
  3. glazewm-fix.exe with '#fff': what the user gets instead of a panic.
#>
param([string] $Dir = 'C:\g3', [string] $User = 'User', [switch] $OnlyMeasure)
$ErrorActionPreference = 'Stop'
$cfgDir = "$HOME\.glzr\glazewm"
$cfg = "$cfgDir\config.yaml"
$errLog = "$cfgDir\errors.log"
Get-ChildItem "$Dir\glazewm-*.exe" | ForEach-Object { "$($_.Name) sha256=$((Get-FileHash $_.FullName).Hash)" }

function Start-AsUser([string] $Name, [string] $Exe, [string] $Arguments) {
  $action = if ($Arguments) { New-ScheduledTaskAction -Execute $Exe -Argument $Arguments } else { New-ScheduledTaskAction -Execute $Exe }
  $principal = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited
  Register-ScheduledTask -TaskName $Name -Action $action -Principal $principal -Force | Out-Null
  Start-ScheduledTask -TaskName $Name
}
function Stop-All { Get-Process glazewm* -ErrorAction SilentlyContinue | Stop-Process -Force; Stop-ScheduledTask -TaskName 'g3-measure' -ErrorAction SilentlyContinue
  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'Hung-Window|Target-Window|Measure2?\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force } }
function Wait-Done([string] $File, [int] $Seconds) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.Elapsed.TotalSeconds -lt $Seconds) { if ((Test-Path $File) -and ((Get-Content $File -Tail 1) -eq 'done')) { return }; Start-Sleep -Seconds 2 }
  "timed out after $Seconds s waiting for $File"
}
function Set-Config([string] $Colour) {
  New-Item -ItemType Directory -Force $cfgDir | Out-Null
  $text = Get-Content "$Dir\config.yaml" -Raw
  if ($Colour) { $text = ([regex] "color: '#[0-9a-fA-F]{6,8}'").Replace($text, "color: '$Colour'", 1) }
  Set-Content $cfg $text -NoNewline
}
function Show-Leftovers([string] $Exe, [datetime] $Since) {
  "processes 15 s after start: $(@(Get-Process glazewm* -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name) pid $($_.Id) threads $($_.Threads.Count)" }) -join '; ')"
  "port 6123 listening: $(@(Get-NetTCPConnection -LocalPort 6123 -State Listen -ErrorAction SilentlyContinue).Count)"
  "errors.log:"; if (Test-Path $errLog) { Get-Content $errLog | ForEach-Object { "  $_" } } else { '  (missing)' }
  "Application event log for glazewm since start:"
  Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $Since } -ErrorAction SilentlyContinue |
    Where-Object { $_.Message -match 'glazewm' } | ForEach-Object { "  $($_.TimeCreated.ToString('HH:mm:ss')) $($_.ProviderName) $($_.Id): $(($_.Message -split "`n")[0..3] -join ' | ')" }
}

Stop-All; Start-Sleep -Seconds 2
"== 1: glazewm-fix, normal config"
Set-Config ''
Start-AsUser 'g3-glazewm' "$Dir\glazewm-fix.exe" ''
Start-Sleep -Seconds 10
Remove-Item "$Dir\measure2.txt" -ErrorAction SilentlyContinue
Start-AsUser 'g3-measure' 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File $Dir\Measure2.ps1"
Wait-Done "$Dir\measure2.txt" 300
Get-Content "$Dir\measure2.txt" -ErrorAction SilentlyContinue
Stop-All; Start-Sleep -Seconds 3
if ($OnlyMeasure) { 'run finished'; return }

"== 2: glazewm-hookonly, colour '#fff'"
Set-Config '#fff'; Remove-Item $errLog -ErrorAction SilentlyContinue
$t = Get-Date
Start-AsUser 'g3-glazewm' "$Dir\glazewm-hookonly.exe" ''
Start-Sleep -Seconds 15
Show-Leftovers 'glazewm-hookonly' $t
Stop-All; Start-Sleep -Seconds 2

"== 3: glazewm-fix, colour '#fff'"
Remove-Item $errLog -ErrorAction SilentlyContinue
$t = Get-Date
Start-AsUser 'g3-glazewm' "$Dir\glazewm-fix.exe" ''
Start-Sleep -Seconds 15
Show-Leftovers 'glazewm-fix' $t
'leaving run 3 running for a screenshot'
'g3-measure' | ForEach-Object { Unregister-ScheduledTask -TaskName $_ -Confirm:$false -ErrorAction SilentlyContinue }
'run finished'
