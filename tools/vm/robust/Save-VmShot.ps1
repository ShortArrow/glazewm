<#
.SYNOPSIS
  Saves the console of the VM as a PNG, from the host (Hyper-V thumbnail API).
#>
param([Parameter(Mandatory)] [string] $Path, [string] $VmName = 'Windows 11 dev environment')
Add-Type -AssemblyName System.Drawing
$ns = 'root\virtualization\v2'
$vm = Get-CimInstance -Namespace $ns -ClassName Msvm_ComputerSystem -Filter "ElementName='$VmName'"
$kbd = Get-CimAssociatedInstance -InputObject $vm -ResultClassName Msvm_Keyboard
Invoke-CimMethod -InputObject $kbd -MethodName PressKey -Arguments @{ keyCode = [uint32]0x10 } | Out-Null
Start-Sleep -Milliseconds 300
Invoke-CimMethod -InputObject $kbd -MethodName ReleaseKey -Arguments @{ keyCode = [uint32]0x10 } | Out-Null
Start-Sleep -Seconds 2
$head = Get-CimAssociatedInstance -InputObject $vm -ResultClassName Msvm_VideoHead | Select-Object -First 1
$w = [int]$head.CurrentHorizontalResolution; $h = [int]$head.CurrentVerticalResolution
$mgmt = Get-CimInstance -Namespace $ns -ClassName Msvm_VirtualSystemManagementService
$res = Invoke-CimMethod -InputObject $mgmt -MethodName GetVirtualSystemThumbnailImage -Arguments @{ TargetSystem = $vm; WidthPixels = [uint16]$w; HeightPixels = [uint16]$h }
$bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format16bppRgb565)
$data = $bmp.LockBits((New-Object System.Drawing.Rectangle(0, 0, $w, $h)), [System.Drawing.Imaging.ImageLockMode]::WriteOnly, $bmp.PixelFormat)
try { for ($y = 0; $y -lt $h; $y++) { [System.Runtime.InteropServices.Marshal]::Copy([byte[]]$res.ImageData, $y * $w * 2, [IntPtr]::Add($data.Scan0, $y * $data.Stride), $w * 2) } }
finally { $bmp.UnlockBits($data) }
$bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
