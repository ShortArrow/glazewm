<#
.SYNOPSIS
  Shows an answering window titled <Name>, activates it, and writes its handle to <Dir>\<Name>.hwnd. Notepad on Windows 11 is not used because its process id does not own its window.
#>
param([string] $Name, [string] $Dir = 'C:\g3')
Add-Type -AssemblyName System.Windows.Forms
$form = New-Object System.Windows.Forms.Form
$form.Text = $Name
$form.Add_Shown({ $form.Activate(); Set-Content "$Dir\$Name.hwnd" ([int64]$form.Handle) })
[System.Windows.Forms.Application]::Run($form)
