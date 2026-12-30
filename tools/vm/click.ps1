# Clicks at a guest screen position through the Hyper-V synthetic mouse.
param(
  [Parameter(Mandatory)][string]$VmName,
  [Parameter(Mandatory)][int]$X,
  [Parameter(Mandatory)][int]$Y,
  [ValidateSet(1, 2)][int]$Button = 1
)
$ns = 'root\virtualization\v2'
$vm = Get-CimInstance -Namespace $ns -ClassName Msvm_ComputerSystem -Filter "ElementName='$VmName'"
$mouse = Get-CimAssociatedInstance -InputObject $vm -ResultClassName Msvm_SyntheticMouse
Invoke-CimMethod -InputObject $mouse -MethodName SetAbsolutePosition -Arguments @{ horizontalPosition = [int32]$X; verticalPosition = [int32]$Y } | Out-Null
Start-Sleep -Milliseconds 300
$r = Invoke-CimMethod -InputObject $mouse -MethodName ClickButton -Arguments @{ buttonIndex = [int32]$Button }
"click ($X,$Y) button $Button -> $($r.ReturnValue)"
