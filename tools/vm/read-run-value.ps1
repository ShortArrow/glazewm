# Prints glazewm's run-at-startup value and whether glazewm is running.
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$value = (Get-ItemProperty $runKey -Name GlazeWM -ErrorAction SilentlyContinue).GlazeWM
"Run value present: $($null -ne $value)  [$value]"
"glazewm running: $([bool](Get-Process glazewm -ErrorAction SilentlyContinue))"
