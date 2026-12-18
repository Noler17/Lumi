param(
    [Parameter(Mandatory)][string]$Checkpoint,
    [Parameter(Mandatory)][ValidateSet('Baseline','Overlay')][string]$Mode
)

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

# The test process uses physical desktop coordinates for both capture and input.
$oldDpi = [LumiDesktopTest]::SetThreadDpiAwarenessContext([IntPtr](-4))
if ($oldDpi -eq [IntPtr]::Zero) { throw 'Could not select physical desktop coordinates' }
$cursor = [LumiDesktopTest+Point]::new()
$restoreCursor = [LumiDesktopTest]::GetCursorPos([ref]$cursor)
$previousForeground = [LumiDesktopTest]::GetForegroundWindow()
if ($previousForeground -eq [IntPtr]::Zero) { throw 'No interactive Windows desktop is available' }
$fixture = [Windows.Forms.Form]::new()
$fixture.Text = 'Lumi desktop verification backdrop'
$fixture.StartPosition = 'CenterScreen'
$fixture.ClientSize = [Drawing.Size]::new(960, 640)
$light = [Drawing.Color]::FromArgb(241, 244, 253)
$dark = [Drawing.Color]::FromArgb(33, 37, 58)
$mint = [Drawing.Color]::FromArgb(154, 245, 218)
$fixture.BackColor = $light
$exe = 'LumiSetup-rebuild.exe'
$title = 'Lumi | Window test'
if ($Mode -eq 'Overlay') {
    $exe = 'Lumi-1.1.exe'
    $title = 'Lumi | Desktop test'
}
$process = $null
$window = [IntPtr]::Zero
try {
    "Actual Windows desktop checks, mode $Mode"
    $fixture.Show()
    Wait-Desktop 300
    $parentOrigin = [LumiDesktopTest+Point]::new()
    [void][LumiDesktopTest]::ClientToScreen($fixture.Handle, [ref]$parentOrigin)
    Click-Point ($parentOrigin.X + 24) ($parentOrigin.Y + 24)
    Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $fixture.Handle) 'The ordinary backdrop has keyboard focus'

    foreach ($exit in @('escape', 'window-close')) {
        $stdout = Join-Path $Checkpoint "$Mode-$exit.log"
        $stderr = Join-Path $Checkpoint "$Mode-$exit-error.log"
        $start = [Diagnostics.ProcessStartInfo]::new((Join-Path $Checkpoint $exe))
        $start.WorkingDirectory = $Checkpoint
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $start.RedirectStandardOutput = $true
        $start.RedirectStandardError = $true
        $process = [Diagnostics.Process]::Start($start)
        $outputTask = $process.StandardOutput.ReadToEndAsync()
        $errorTask = $process.StandardError.ReadToEndAsync()
        $focusStayed = $true
        $timer = [Diagnostics.Stopwatch]::StartNew()
        do {
            Wait-Desktop 20
            $window = [LumiDesktopTest]::FindWindow('GLFW30', $title)
            if ([LumiDesktopTest]::GetForegroundWindow() -ne $fixture.Handle) { $focusStayed = $false }
        } while (-not [LumiDesktopTest]::IsWindowVisible($window) -and $timer.Elapsed.TotalSeconds -lt 5 -and -not $process.HasExited)
        [uint32]$owner = 0
        [void][LumiDesktopTest]::GetWindowThreadProcessId($window, [ref]$owner)
        Assert ($owner -eq $process.Id) "$exit run opens its own native window"
        Assert ([LumiDesktopTest]::IsWindowVisible($window)) 'The native window is visible'
        Wait-Desktop 700
        if ($Mode -eq 'Overlay') {
            Assert ($focusStayed -and [LumiDesktopTest]::GetForegroundWindow() -eq $fixture.Handle) 'Lumi leaves keyboard focus on the ordinary backdrop when launched'
        }
        # Position the actual window inside the backdrop for repeatable screen samples.
        if (-not [LumiDesktopTest]::SetWindowPos($window, [IntPtr]::Zero, $parentOrigin.X + 90, $parentOrigin.Y + 95, 0, 0, 0x15)) {
            throw 'Cannot position the test window'
        }
        Wait-Desktop 250
        $origin = [LumiDesktopTest+Point]::new()
        $size = [LumiDesktopTest+Rect]::new()
        $frame = [LumiDesktopTest+Rect]::new()
        [void][LumiDesktopTest]::ClientToScreen($window, [ref]$origin)
        [void][LumiDesktopTest]::GetClientRect($window, [ref]$size)
        [void][LumiDesktopTest]::GetWindowRect($window, [ref]$frame)
        "OBSERVED  client origin $($origin.X),$($origin.Y), frame $($frame.Left),$($frame.Top), fixture origin $($parentOrigin.X),$($parentOrigin.Y)"
        $style = [LumiDesktopTest]::GetWindowLong($window, -16)
        if ($Mode -eq 'Overlay') {
            Assert (($style -band 0x00C40000) -eq 0 -and $frame.Left -eq $origin.X -and $frame.Top -eq $origin.Y -and $frame.Right - $frame.Left -eq $size.Right -and $frame.Bottom - $frame.Top -eq $size.Bottom) 'No title bar or frame and native bounds match the client area'
            Assert (([LumiDesktopTest]::GetWindowLong($window, -20) -band 8) -ne 0) 'Windows marks Lumi topmost'
            if ($exit -eq 'escape') {
                foreach ($backdrop in @($light, $dark)) {
                    $fixture.BackColor = $backdrop
                    $fixture.Refresh()
                    Wait-Desktop 200
                    $name = if ($backdrop -eq $light) { 'light' } else { 'dark' }
                    $pixels = Read-WindowPixels $origin $size "overlay-$name.png"
                    try {
                        $margin = $pixels.GetPixel(8, 8).ToArgb()
                        $cutout = $pixels.GetPixel(74, 53).ToArgb()
                        $crescent = $pixels.GetPixel(38, 64).ToArgb()
                        "OBSERVED  $name margin/cutout/mint = {0:X8}/{1:X8}/{2:X8}" -f $margin, $cutout, $crescent
                        Assert ($margin -eq $backdrop.ToArgb() -and $cutout -eq $backdrop.ToArgb() -and $crescent -eq $mint.ToArgb()) "On the focused $name backdrop, its color shows through the margin and cutout while Lumi's crescent stays above it"
                    } finally { $pixels.Dispose() }
                }
            }
        } else {
            Assert ($size.Right -eq 640 -and $size.Bottom -eq 360 -and ($style -band 0x00C00000) -ne 0) 'Ordinary window has a decorated 640 x 360 client area'
            Click-Point ($origin.X + 294) ($origin.Y + 64)
            Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $window) 'Lumi can receive keyboard focus when clicked'
            if ($exit -eq 'escape') {
                $pixels = Read-WindowPixels $origin $size 'baseline-window.png'
                try {
                    Assert ($pixels.GetPixel(294, 105).ToArgb() -eq $mint.ToArgb() -and $pixels.GetPixel(8, 8).ToArgb() -eq [Drawing.Color]::FromArgb(31, 27, 58).ToArgb()) 'Ordinary window displays the original mint and opaque purple pixels'
                } finally { $pixels.Dispose() }
            }
        }
        if ($Mode -eq 'Overlay') {
            Click-Point ($origin.X + 38) ($origin.Y + 64)
            Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $window) 'Lumi can receive keyboard focus when clicked'
        }
        if ($exit -eq 'escape') {
            Press-Key 0x1B
        } elseif ($Mode -eq 'Overlay') {
            Press-Key 0x73 -Alt
        } else {
            $button = [LumiDesktopTest]::FindCloseButton($window)
            "OBSERVED  close button bounds $($button.Left),$($button.Top),$($button.Right),$($button.Bottom)"
            if ($button.Right -le $button.Left) { throw 'Windows did not report a visible Close button' }
            Click-Point ([int](($button.Left + $button.Right)/2)) ([int](($button.Top + $button.Bottom)/2))
        }
        if (-not $process.WaitForExit(5000)) { throw "$exit did not close the process" }
        $log = $outputTask.GetAwaiter().GetResult()
        Set-Content -LiteralPath $stdout -Value $log
        Set-Content -LiteralPath $stderr -Value $errorTask.GetAwaiter().GetResult()
        Assert ($process.ExitCode -eq 0 -and $log -match 'Closed after ([1-9][0-9]*) frames') "$exit returns code 0 after drawing frames"
        ($log -split "\r?\n") | Where-Object { $_ -match '^raylib |^Closed after ' }
        $process.Dispose()
        $process = $null
        $window = [IntPtr]::Zero
        Click-Point ($parentOrigin.X + 24) ($parentOrigin.Y + 24)
    }
} finally {
    if ($null -ne $process) {
        if (-not $process.HasExited -and $window -ne [IntPtr]::Zero) {
            [void][LumiDesktopTest]::PostMessage($window, 0x10, [UIntPtr]::Zero, [IntPtr]::Zero)
            [void]$process.WaitForExit(1500)
        }
        if ($process.HasExited) {
            Set-Content -LiteralPath $stdout -Value $outputTask.GetAwaiter().GetResult()
            Set-Content -LiteralPath $stderr -Value $errorTask.GetAwaiter().GetResult()
        }
        $process.Dispose()
    }
    $fixture.Dispose()
    if ($restoreCursor) { [void][LumiDesktopTest]::SetCursorPos($cursor.X, $cursor.Y) }
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($oldDpi)
}
