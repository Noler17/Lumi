param([ValidateSet(96,144)][int]$TargetDpi = 96)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class LumiDesktopTest {
    [StructLayout(LayoutKind.Sequential)]
    public struct Point { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)]
    public struct Rect { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    public struct CaptionInfo {
        public uint Size;
        public Rect Title;
        [MarshalAs(UnmanagedType.ByValArray, SizeConst = 6)] public uint[] State;
        [MarshalAs(UnmanagedType.ByValArray, SizeConst = 6)] public Rect[] Bounds;
    }
    [DllImport("user32.dll", EntryPoint = "SendMessageW")]
    private static extern IntPtr ReadCaption(IntPtr window, uint message, IntPtr word, ref CaptionInfo info);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr window, ref Point point);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Rect rect);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr window, out Rect rect);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr window, int index);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out Point point);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, int x, int y, uint data, UIntPtr extra);
    [DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);
    [DllImport("user32.dll")] public static extern IntPtr FindWindow(string windowClass, string title);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr window);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, uint message, UIntPtr word, IntPtr data);
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
    public static Rect FindCloseButton(IntPtr window) {
        var info = new CaptionInfo();
        info.Size = (uint)Marshal.SizeOf(typeof(CaptionInfo));
        info.State = new uint[6];
        info.Bounds = new Rect[6];
        ReadCaption(window, 0x033F, IntPtr.Zero, ref info);
        return info.Bounds[5];
    }
}
"@

function Assert($Condition, $Message) {
    if (-not $Condition) { throw $Message }
    Write-Output "PASS  $Message"
}

function Wait-Desktop([int]$Milliseconds) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while ($timer.Elapsed.TotalMilliseconds -lt $Milliseconds) {
        [Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 15
    }
}

function Click-Point([int]$X, [int]$Y) {
    if (-not [LumiDesktopTest]::SetCursorPos($X, $Y)) { throw "Could not position the cursor" }
    [LumiDesktopTest]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 30
    [LumiDesktopTest]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 150
}

function Press-Key([byte]$Key, [switch]$Alt) {
    if ($Alt) { [LumiDesktopTest]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero) }
    [LumiDesktopTest]::keybd_event($Key, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 70
    [LumiDesktopTest]::keybd_event($Key, 0, 2, [UIntPtr]::Zero)
    if ($Alt) { [LumiDesktopTest]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero) }
}

function Read-WindowPixels($Origin, $Size, [string]$Capture) {
    $bitmap = [Drawing.Bitmap]::new($Size.Right, $Size.Bottom)
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.CopyFromScreen($Origin.X, $Origin.Y, 0, 0, $bitmap.Size)
        $bitmap.Save((Join-Path $Checkpoint $Capture), [Drawing.Imaging.ImageFormat]::Png)
        return $bitmap
    } catch {
        $bitmap.Dispose()
        throw
    } finally { $graphics.Dispose() }
}


function Get-ClientOrigin {
    $point = [LumiDesktopTest+Point]::new()
    [void][LumiDesktopTest]::ClientToScreen($window, [ref]$point)
    $point
}

function Move-Pointer([int]$X, [int]$Y) {
    if (-not [LumiDesktopTest]::SetCursorPos($X, $Y)) { throw 'Pointer move failed' }
    Wait-Desktop 110
}

function Set-LeftButton([bool]$Down) {
    $flag = if ($Down) { 2 } else { 4 }
    [LumiDesktopTest]::mouse_event($flag, 0, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 100
}


$previousDpi = [LumiDesktopTest]::SetThreadDpiAwarenessContext([IntPtr](-4))
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('lumi-live-dpi-' + [guid]::NewGuid())
$directory = Join-Path $testRoot 'Lumi'
New-Item -ItemType Directory -Path $directory -Force | Out-Null
Set-Content -LiteralPath (Join-Path $directory 'pet_save.txt') -Value 'LUMI 1 20 75 0 50' -Encoding ascii
$start = [Diagnostics.ProcessStartInfo]::new((Resolve-Path (Join-Path $PSScriptRoot '../../Lumi.exe')).Path)
$start.Environment['LOCALAPPDATA'] = $testRoot
$start.UseShellExecute = $false
$start.CreateNoWindow = $true
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
$process = [Diagnostics.Process]::Start($start)
$stdout = $process.StandardOutput.ReadToEndAsync()
$stderr = $process.StandardError.ReadToEndAsync()
$window = [IntPtr]::Zero
try {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        Wait-Desktop 50
        $window = [LumiDesktopTest]::FindWindow('GLFW30','Lumi')
    } while (![LumiDesktopTest]::IsWindowVisible($window) -and !$process.HasExited -and $timer.Elapsed.TotalSeconds -lt 5)
    [uint32]$owner = 0
    [void][LumiDesktopTest]::GetWindowThreadProcessId($window,[ref]$owner)
    Assert ($owner -eq $process.Id -and [LumiDesktopTest]::IsWindowVisible($window)) 'Live release process is visible'
    $initialDpi = [LumiDesktopTest]::GetDpiForWindow($window)
    Assert ($initialDpi -ne $TargetDpi) "Initial Windows DPI is $initialDpi"
    $work = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $size = [LumiDesktopTest+Rect]::new()
    [void][LumiDesktopTest]::GetClientRect($window,[ref]$size)
    [void][LumiDesktopTest]::SetWindowPos($window,[IntPtr]::Zero,($work.Right - $size.Right),($work.Bottom - $size.Bottom),0,0,0x15)
    "READY  waiting for real Windows DPI $TargetDpi"
    $timer.Restart()
    do { Wait-Desktop 180 } while ([LumiDesktopTest]::GetDpiForWindow($window) -ne $TargetDpi -and $timer.Elapsed.TotalSeconds -lt 80)
    Assert ([LumiDesktopTest]::GetDpiForWindow($window) -eq $TargetDpi) "Windows changed the live window to DPI $TargetDpi"
    Wait-Desktop 1500
    [void][LumiDesktopTest]::GetClientRect($window,[ref]$size)
    $newWork = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $origin = Get-ClientOrigin
    Assert ($size.Right -eq 128*($TargetDpi/96.0) -and $origin.X -ge $newWork.Left -and $origin.Y -ge $newWork.Top -and $origin.X + $size.Right -le $newWork.Right -and $origin.Y + $size.Bottom -le $newWork.Bottom) 'The existing pet recalculates physical size and work-area bounds without restart'
    [void][LumiDesktopTest]::PostMessage($window,0x10,[UIntPtr]::Zero,[IntPtr]::Zero)
    if (!$process.WaitForExit(3000)) { throw 'Live scale test did not close' }
    $log = $stdout.GetAwaiter().GetResult()
    Set-Content -LiteralPath (Join-Path $PSScriptRoot "live-dpi-app-$TargetDpi.log") -Value $log
    ($log -split "\r?\n") | Where-Object { $_ -match '^Display updated' }
    Assert ($log.Contains('Display updated:') -and $process.ExitCode -eq 0) 'The program reports a new calibration and exits cleanly'
} finally {
    if (!$process.HasExited) {
        [void][LumiDesktopTest]::PostMessage($window,0x10,[UIntPtr]::Zero,[IntPtr]::Zero)
        if (!$process.WaitForExit(1500)) { $process.Kill(); $process.WaitForExit() }
    }
    $process.Dispose()
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($previousDpi)
}
