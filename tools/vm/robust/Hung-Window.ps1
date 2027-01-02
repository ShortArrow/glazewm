<#
.SYNOPSIS
  Shows a window titled "hung-window", writes its handle to <Dir>\hung.hwnd, and 3 s later blocks its UI thread with Thread.Sleep so it stops answering messages. The handlers are C#, because a PowerShell script block is not guaranteed to run on the UI thread.
.PARAMETER Seconds
  How long the UI thread stays blocked before the window closes.
#>
param([int] $Seconds = 240, [string] $Dir = 'C:\g3')
Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System;
using System.IO;
using System.Threading;
using System.Windows.Forms;

public class HungForm : Form
{
    readonly int seconds;
    readonly string handleFile;

    public HungForm(int seconds, string handleFile) { this.seconds = seconds; this.handleFile = handleFile; Text = "hung-window"; }

    protected override void OnShown(EventArgs e)
    {
        base.OnShown(e);
        File.WriteAllText(handleFile, Handle.ToInt64().ToString());
        var timer = new System.Windows.Forms.Timer { Interval = 3000 };
        timer.Tick += (s, a) => { timer.Stop(); Thread.Sleep(seconds * 1000); Close(); };
        timer.Start();
    }
}
'@
[System.Windows.Forms.Application]::Run((New-Object HungForm($Seconds, "$Dir\hung.hwnd")))
