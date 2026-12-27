# Saves the console screen of a running Hyper-V guest as a PNG.
param(
  [Parameter(Mandatory)][string]$VmName,
  [Parameter(Mandatory)][string]$Path
)

Add-Type -AssemblyName System.Drawing
$ns = 'root\virtualization\v2'
$vm = Get-CimInstance -Namespace $ns -ClassName Msvm_ComputerSystem -Filter "ElementName='$VmName'"

# Wake the display with Shift, which types nothing and dismisses nothing.
$kbd = Get-CimAssociatedInstance -InputObject $vm -ResultClassName Msvm_Keyboard
Invoke-CimMethod -InputObject $kbd -MethodName PressKey -Arguments @{ keyCode = [uint32]0x10 } | Out-Null
Start-Sleep -Milliseconds 300
Invoke-CimMethod -InputObject $kbd -MethodName ReleaseKey -Arguments @{ keyCode = [uint32]0x10 } | Out-Null
Start-Sleep -Seconds 3

$head = Get-CimAssociatedInstance -InputObject $vm -ResultClassName Msvm_VideoHead | Select-Object -First 1
$w = [int]$head.CurrentHorizontalResolution
$h = [int]$head.CurrentVerticalResolution
$mgmt = Get-CimInstance -Namespace $ns -ClassName Msvm_VirtualSystemManagementService
$res = Invoke-CimMethod -InputObject $mgmt -MethodName GetVirtualSystemThumbnailImage -Arguments @{
  TargetSystem = $vm; WidthPixels = [uint16]$w; HeightPixels = [uint16]$h
}

$bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format16bppRgb565)
$data = $bmp.LockBits((New-Object System.Drawing.Rectangle(0, 0, $w, $h)), [System.Drawing.Imaging.ImageLockMode]::WriteOnly, $bmp.PixelFormat)
try {
  $srcStride = $w * 2
  for ($y = 0; $y -lt $h; $y++) {
    [System.Runtime.InteropServices.Marshal]::Copy([byte[]]$res.ImageData, $y * $srcStride, [IntPtr]::Add($data.Scan0, $y * $data.Stride), $srcStride)
  }
} finally { $bmp.UnlockBits($data) }
$bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
"$Path ${w}x$h"
