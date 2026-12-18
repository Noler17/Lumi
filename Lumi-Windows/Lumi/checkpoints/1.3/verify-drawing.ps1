param([int]$ExpectedDpi = 144)
$Checkpoint = $PSScriptRoot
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
if ($previousDpi -eq [IntPtr]::Zero) { throw 'Per-monitor Windows DPI context unavailable' }
$cursor = [LumiDesktopTest+Point]::new()
$canRestore = [LumiDesktopTest]::GetCursorPos([ref]$cursor)
$backdrop = [Windows.Forms.Form]::new()
$backdrop.Text = 'Lumi input verification backdrop'
$backdrop.StartPosition = 'CenterScreen'
$backdrop.ClientSize = [Drawing.Size]::new(900, 560)
$backdrop.BackColor = [Drawing.Color]::FromArgb(240, 242, 250)
$process = $null
$window = [IntPtr]::Zero
$buttonDown = $false
try {
    $backdrop.Show()
    Wait-Desktop 200
    $fixturePoint = [LumiDesktopTest+Point]::new()
    [void][LumiDesktopTest]::ClientToScreen($backdrop.Handle, [ref]$fixturePoint)
    $backdrop.Activate()
    [void][LumiDesktopTest]::SetForegroundWindow($backdrop.Handle)
    Click-Point ($fixturePoint.X + 20) ($fixturePoint.Y + 20)
    Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $backdrop.Handle) 'Backdrop starts focused'
    $screen = [Windows.Forms.Screen]::PrimaryScreen
    $work = $screen.WorkingArea
    $bounds = $screen.Bounds
    $start = [Diagnostics.ProcessStartInfo]::new((Join-Path $Checkpoint 'Lumi-1.3.exe'))
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $process = [Diagnostics.Process]::Start($start)
    $output = $process.StandardOutput.ReadToEndAsync()
    $errors = $process.StandardError.ReadToEndAsync()
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $focusStayed = $true
    do {
        Wait-Desktop 25
        $window = [LumiDesktopTest]::FindWindow('GLFW30', 'Lumi | Desktop test')
        if ([LumiDesktopTest]::GetForegroundWindow() -ne $backdrop.Handle) { $focusStayed = $false }
    } while (-not [LumiDesktopTest]::IsWindowVisible($window) -and !$process.HasExited -and $timer.Elapsed.TotalSeconds -lt 5)
    [uint32]$owner = 0
    [void][LumiDesktopTest]::GetWindowThreadProcessId($window, [ref]$owner)
    Assert ($owner -eq $process.Id -and [LumiDesktopTest]::IsWindowVisible($window)) 'Lumi opens a visible window'
    Assert ($focusStayed -and [LumiDesktopTest]::GetForegroundWindow() -eq $backdrop.Handle) 'Calibration and launch preserve foreground focus'

    $dpi = [LumiDesktopTest]::GetDpiForWindow($window)
    $scale = $dpi / 96.0
    $size = [LumiDesktopTest+Rect]::new()
    [void][LumiDesktopTest]::GetClientRect($window, [ref]$size)
    "OBSERVED  Windows DPI $dpi, work $($work.X) $($work.Y) $($work.Width) $($work.Height), client $($size.Right) $($size.Bottom)"
    Assert ($dpi -eq $ExpectedDpi) "Windows reports DPI $ExpectedDpi"
    Assert ($size.Right -eq 128*$scale -and $size.Bottom -eq 128*$scale) 'A 128-logical-pixel overlay has the expected native dimensions'


    Wait-Desktop 400
    $origin = Get-ClientOrigin
    Click-Point ($origin.X + [int](62*$scale)) ($origin.Y + [int](60*$scale))
    Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $window) 'Clicked fox accepts keyboard focus'
    $poses = @{'idle-light'=0; 'blink-light'=0x42; 'walking-right'=0x27; 'walking-left'=0x25; 'sleep-dark'=0x53; 'idle-dark'=0}
    foreach ($pose in 'idle-light','blink-light','walking-right','walking-left','sleep-dark','idle-dark') {
        if ($pose.EndsWith('-dark')) {
            $backdrop.BackColor = [Drawing.Color]::FromArgb(32, 29, 46)
            $backdrop.Refresh()
        }
        $key = [byte]$poses[$pose]
        $keyFlags = if ($pose.StartsWith('walking')) { 1 } else { 0 }
        if ($key) { [LumiDesktopTest]::keybd_event($key, 0, $keyFlags, [UIntPtr]::Zero) }
        try {
            Wait-Desktop 120
            $pixels = Read-WindowPixels $origin $size "$pose.png"
            try {
                $mintColor = [Drawing.Color]::FromArgb(154, 245, 218).ToArgb()
                $wing = if ($pose -eq 'walking-left') { 27 } else { 101 }
                $wingY = if ($pose -eq 'sleep-dark') { 82 } else { 77 }
                $ear = if ($pose -eq 'walking-left') { 35 } else { 93 }
                $earY = if ($pose -eq 'sleep-dark') { 45 } else { 33 }
                $inkColor = [Drawing.Color]::FromArgb(43, 35, 65).ToArgb()
                Assert ($pixels.GetPixel([int]($wing*$scale),[int]($wingY*$scale)).ToArgb() -eq $mintColor) "$pose shows the mint wing"
                Assert ($pixels.GetPixel([int]($ear*$scale),[int]($earY*$scale)).ToArgb() -ne $backdrop.BackColor.ToArgb()) "$pose shows a tall ear"
                if ($pose.StartsWith('idle') -or $pose.StartsWith('blink')) {
                    Assert ($pixels.GetPixel([int](64*$scale),[int](48*$scale)).ToArgb() -eq $mintColor) "$pose shows the crescent"
                    Assert ($pixels.GetPixel([int](51*$scale),[int](109*$scale)).ToArgb() -eq $inkColor -and $pixels.GetPixel([int](82*$scale),[int](109*$scale)).ToArgb() -eq $inkColor) "$pose preserves both paw positions"
                }
            } finally { $pixels.Dispose() }
        } finally {
            if ($key) { [LumiDesktopTest]::keybd_event($key, 0, (2 -bor $keyFlags), [UIntPtr]::Zero) }
        }
    }
    Press-Key 0x1B
    if (!$process.WaitForExit(3000)) { throw 'Escape did not close Lumi' }
    Assert ($process.ExitCode -eq 0) 'Escape exits cleanly after drawing'
} finally {
    if ($null -ne $process) {
        if (!$process.HasExited -and $window -ne [IntPtr]::Zero) {
            [void][LumiDesktopTest]::PostMessage($window, 0x10, [UIntPtr]::Zero, [IntPtr]::Zero)
            [void]$process.WaitForExit(2000)
        }
        if ($process.HasExited) {
            Set-Content -LiteralPath (Join-Path $Checkpoint 'drawing-app.log') -Value $output.GetAwaiter().GetResult()
            $errors.GetAwaiter().GetResult()
        }
        $process.Dispose()
    }
    $backdrop.Dispose()
    if ($canRestore) { [void][LumiDesktopTest]::SetCursorPos($cursor.X, $cursor.Y) }
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($previousDpi)
}
