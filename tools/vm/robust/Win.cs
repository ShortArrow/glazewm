using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

/// Helpers for measuring how long a GlazeWM keybinding takes to move the foreground window.
public static class Win
{
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort vk, scan; public uint flags, time; public IntPtr extra; }
    [StructLayout(LayoutKind.Explicit, Size = 40)] struct INPUT { [FieldOffset(0)] public uint type; [FieldOffset(8)] public KEYBDINPUT ki; }

    [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] inputs, int size);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("ntdll.dll")] static extern int NtSuspendProcess(IntPtr h);
    [DllImport("ntdll.dll")] static extern int NtResumeProcess(IntPtr h);

    const ushort VK_SHIFT = 0x10, VK_MENU = 0x12;
    const uint KEYUP = 2;

    static INPUT Key(ushort vk, bool up)
    {
        var i = new INPUT { type = 1 };
        i.ki.vk = vk; i.ki.flags = up ? KEYUP : 0;
        return i;
    }

    /// Presses Alt+Shift+<vk> and releases it.
    public static void Chord(ushort vk)
    {
        var seq = new[] { Key(VK_MENU, false), Key(VK_SHIFT, false), Key(vk, false), Key(vk, true), Key(VK_SHIFT, true), Key(VK_MENU, true) };
        SendInput((uint)seq.Length, seq, Marshal.SizeOf(typeof(INPUT)));
    }

    /// Sends Alt+Shift+<vk> and returns the milliseconds until the rectangle of `h` changes, or -1 after `timeoutMs`.
    public static long TimeMove(IntPtr h, ushort vk, int timeoutMs)
    {
        RECT before; GetWindowRect(h, out before);
        var sw = Stopwatch.StartNew();
        Chord(vk);
        while (sw.ElapsedMilliseconds < timeoutMs)
        {
            RECT now; GetWindowRect(h, out now);
            if (now.L != before.L || now.T != before.T || now.R != before.R || now.B != before.B) return sw.ElapsedMilliseconds;
            Thread.Sleep(2);
        }
        return -1;
    }

    /// Taps Alt so this process counts as the source of the last input, then brings `h` to the foreground.
    public static bool Focus(IntPtr h)
    {
        var seq = new[] { Key(VK_MENU, false), Key(VK_MENU, true) };
        SendInput((uint)seq.Length, seq, Marshal.SizeOf(typeof(INPUT)));
        return SetForegroundWindow(h);
    }

    [DllImport("user32.dll")] public static extern bool IsHungAppWindow(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr SendMessageTimeoutW(IntPtr h, uint msg, IntPtr w, IntPtr l, uint flags, uint timeoutMs, out IntPtr result);
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);

    /// Returns the top-level windows owned by process `pid`.
    public static IntPtr[] WindowsOf(int pid)
    {
        var list = new System.Collections.Generic.List<IntPtr>();
        EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid) list.Add(h); return true; }, IntPtr.Zero);
        return list.ToArray();
    }

    /// Sends WM_NULL to `h` and returns how many milliseconds the owning thread took to answer, or -1 after `timeoutMs`.
    public static long Ping(IntPtr h, uint timeoutMs)
    {
        var sw = Stopwatch.StartNew();
        IntPtr r;
        var ok = SendMessageTimeoutW(h, 0, IntPtr.Zero, IntPtr.Zero, 0 /* SMTO_NORMAL */, timeoutMs, out r);
        return ok == IntPtr.Zero ? -1 : sw.ElapsedMilliseconds;
    }

    public static int Suspend(int pid) { using (var p = Process.GetProcessById(pid)) return NtSuspendProcess(p.Handle); }
    public static int Resume(int pid) { using (var p = Process.GetProcessById(pid)) return NtResumeProcess(p.Handle); }
}
