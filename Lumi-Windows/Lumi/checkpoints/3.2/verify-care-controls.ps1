param([int]$ExpectedDpi = 144, [switch]$ExhaustionFixture)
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
    $exe = if ($ExhaustionFixture) { 'Lumi-3.2-exhaustion-fixture.exe' } else { 'Lumi-3.2.exe' }
    $start = [Diagnostics.ProcessStartInfo]::new((Join-Path $Checkpoint $exe))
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


    Wait-Desktop 300
    $origin = Get-ClientOrigin
    Click-Point ($origin.X + [int](8*$scale)) ($origin.Y + [int](8*$scale))
    Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $window) 'Lumi accepts keyboard focus'
    Press-Key 0x52
    if ($ExhaustionFixture) {
        $blue = [Drawing.Color]::FromArgb(123,183,255).ToArgb()
        $green = [Drawing.Color]::FromArgb(139,234,137).ToArgb()
        $shieldY = [int](74*$scale)
        Press-Key 0x4D
        Press-Key 0x0D
        Wait-Desktop 150
        $pixels = Read-WindowPixels $origin $size 'high-affection-chew.png'
        try {
            Assert ($pixels.GetPixel([int](32*$scale),[int](91*$scale)).ToArgb() -eq $green) 'Affection at least 75 displays the additional leaves'
            $shield = (4..10) | Where-Object { $pixels.GetPixel($_,$shieldY).ToArgb() -eq $blue }
            Assert (@($shield).Count -eq 0) 'Zero-energy Lumi finishes chewing before raising the sleep shield'
        } finally { $pixels.Dispose() }
        Wait-Desktop 2600
        $pixels = Read-WindowPixels $origin $size 'exhaustion-after-chew.png'
        try {
            $shield = (4..10) | Where-Object { $pixels.GetPixel($_,$shieldY).ToArgb() -eq $blue }
            Assert (@($shield).Count -gt 0) 'The shield appears after chewing finishes'
        } finally { $pixels.Dispose() }
        Press-Key 0x73 -Alt
        if (!$process.WaitForExit(3000)) { throw 'Alt+F4 did not close Lumi' }
        $log = $output.GetAwaiter().GetResult()
        Assert ($log.Contains('Needs: 0 75 0 77')) 'One accepted bite clamps hunger and awards affection once at zero energy'
        return
    }
    Press-Key 0x4D
    Press-Key 0x0D
    Wait-Desktop 120
    $pixels = Read-WindowPixels $origin $size 'feed-leaves.png'
    try {
        $green = [Drawing.Color]::FromArgb(139,234,137).ToArgb()
        Assert ($pixels.GetPixel([int](14*$scale),[int](67*$scale)).ToArgb() -eq $green) 'Feed displays static leaves with reduced motion'
    } finally { $pixels.Dispose() }

    Press-Key 0x4D
    $panel = Get-ClientOrigin
    $panelSize = [LumiDesktopTest+Rect]::new()
    [void][LumiDesktopTest]::GetClientRect($window, [ref]$panelSize)
    $pixels = Read-WindowPixels $panel $panelSize 'care-menu.png'
    try {
        $mint = [Drawing.Color]::FromArgb(154,245,218).ToArgb()
        Assert ($pixels.GetPixel([int](310*$scale),[int](211*$scale)).ToArgb() -eq $mint) 'Competing care and Games are skipped while feeding'
    } finally { $pixels.Dispose() }
    Press-Key 0x0D
    Wait-Desktop 2500
    Press-Key 0x1B
    Wait-Desktop 100
    Press-Key 0x0D
    Wait-Desktop 100

    Press-Key 0x4D
    Press-Key 0x09
    Press-Key 0x0D
    Wait-Desktop 100
    $pixels = Read-WindowPixels $origin $size 'play-star.png'
    try {
        $gold = [Drawing.Color]::FromArgb(255,214,119).ToArgb()
        Assert ($pixels.GetPixel([int](104*$scale),[int](51*$scale)).ToArgb() -eq $gold) 'Play displays its static star with reduced motion'
    } finally { $pixels.Dispose() }

    Wait-Desktop 1950
    Press-Key 0x4D
    Press-Key 0x09
    Wait-Desktop 100
    Press-Key 0x09
    Press-Key 0x0D
    Wait-Desktop 100
    $pixels = Read-WindowPixels $origin $size 'sleep-shield.png'
    $pixels.Dispose()
    Press-Key 0x4D
    Press-Key 0x09
    Wait-Desktop 100
    Press-Key 0x09
    Press-Key 0x0D
    Wait-Desktop 100

    Press-Key 0x4D
    [LumiDesktopTest]::keybd_event(0x10, 0, 0, [UIntPtr]::Zero)
    Press-Key 0x09
    [LumiDesktopTest]::keybd_event(0x10, 0, 2, [UIntPtr]::Zero)
    Press-Key 0x0D
    if (!$process.WaitForExit(3000)) { throw 'Menu Exit did not close Lumi' }
    $log = $output.GetAwaiter().GetResult()
    ($log -split "\r?\n") | Where-Object { $_ -match '^(Care:|Needs:|Closed|Screen:)' }
    $care = [regex]::Matches($log,'(?m)^Care: (.+)') | ForEach-Object { $_.Groups[1].Value.Trim() }
    Assert (($care -join ',') -eq 'Munch...,Already full,Catch the star!,Good night,Already asleep') 'Care actions and refusals are delivered in the expected order, once each'
    Assert ($log.Contains('Needs: 0 75 80 52') -and $log.Contains('Needs: 0 90 70 55')) 'Feed and Play apply the expected four stat values'
    Assert ($process.ExitCode -eq 0) 'Menu Exit works while Lumi is asleep'
} finally {
    if ($buttonDown) { Set-LeftButton $false }
    if ($null -ne $process) {
        if (!$process.HasExited -and $window -ne [IntPtr]::Zero) {
            [void][LumiDesktopTest]::PostMessage($window, 0x10, [UIntPtr]::Zero, [IntPtr]::Zero)
            [void]$process.WaitForExit(2000)
        }
        if ($process.HasExited) {
            $logName = if ($ExhaustionFixture) { 'care-exhaustion-app.log' } else { 'care-app.log' }
            Set-Content -LiteralPath (Join-Path $Checkpoint $logName) -Value $output.GetAwaiter().GetResult()
            $errors.GetAwaiter().GetResult()
        }
        $process.Dispose()
    }
    $backdrop.Dispose()
    if ($canRestore) { [void][LumiDesktopTest]::SetCursorPos($cursor.X, $cursor.Y) }
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($previousDpi)
}
