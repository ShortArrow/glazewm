# Presses a key chord on a Hyper-V guest's console through the synthetic
# keyboard. Keys are virtual-key codes, held in order and released in reverse.
param(
  [Parameter(Mandatory)][string]$VmName,
  [Parameter(Mandatory)][uint32[]]$Keys
)

$vm = Get-CimInstance -Namespace 'root\virtualization\v2' -ClassName Msvm_ComputerSystem -Filter "ElementName='$VmName'"
$kbd = Get-CimAssociatedInstance -InputObject $vm -ResultClassName Msvm_Keyboard
foreach ($k in $Keys) {
  Invoke-CimMethod -InputObject $kbd -MethodName PressKey -Arguments @{ keyCode = $k } | Out-Null
  Start-Sleep -Milliseconds 100
}
[array]::Reverse($Keys)
foreach ($k in $Keys) {
  Invoke-CimMethod -InputObject $kbd -MethodName ReleaseKey -Arguments @{ keyCode = $k } | Out-Null
  Start-Sleep -Milliseconds 100
}
"pressed: $($Keys -join ',')"
