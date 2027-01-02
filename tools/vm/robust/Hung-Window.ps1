<#
.SYNOPSIS
  Shows a window titled "hung-window", lets GlazeWM manage it, then blocks its UI thread so it stops answering messages.
.PARAMETER Seconds
  How long the UI thread stays blocked before the window closes.
#>
param([int] $Seconds = 240)
Add-Type -AssemblyName System.Windows.Forms
$form = New-Object System.Windows.Forms.Form
$form.Text = 'hung-window'
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 3000
$timer.Add_Tick({ $timer.Stop(); Start-Sleep -Seconds $Seconds; $form.Close() })
$form.Add_Shown({ $timer.Start() })
[System.Windows.Forms.Application]::Run($form)
