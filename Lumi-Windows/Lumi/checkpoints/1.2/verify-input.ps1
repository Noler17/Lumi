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
    $start = [Diagnostics.ProcessStartInfo]::new((Join-Path $Checkpoint 'Lumi-1.2-test.exe'))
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

    $origin = Get-ClientOrigin
    $marginX = $origin.X + [int](8*$scale)
    $marginY = $origin.Y + [int](8*$scale)
    $bodyX = $origin.X + [int](38*$scale)
    $bodyY = $origin.Y + [int](64*$scale)
    Click-Point $marginX $marginY
    "OBSERVED  margin delivered focus to Lumi: $([LumiDesktopTest]::GetForegroundWindow() -eq $window)"
    $pixels = Read-WindowPixels $origin $size "overlay-$dpi.png"
    try {
        $background = $pixels.GetPixel([int](8*$scale), [int](8*$scale)).ToArgb()
        $cutout = $pixels.GetPixel([int](74*$scale), [int](53*$scale)).ToArgb()
        $body = $pixels.GetPixel([int](38*$scale), [int](64*$scale)).ToArgb()
        "OBSERVED  margin/cutout/mint = {0:X8}/{1:X8}/{2:X8}" -f $background,$cutout,$body
        Assert ($body -eq [Drawing.Color]::FromArgb(154,245,218).ToArgb() -and $background -eq $backdrop.BackColor.ToArgb() -and $cutout -eq $background) 'Transparency and scaled crescent render'
    } finally { $pixels.Dispose() }

    Move-Pointer $bodyX $bodyY
    Set-LeftButton $true
    $buttonDown = $true
    Move-Pointer ($bodyX + [int](4*$scale)) $bodyY
    $after = Get-ClientOrigin
    Assert ($after.X -eq $origin.X -and $after.Y -eq $origin.Y) '4 logical pixels do not move the window'
    Set-LeftButton $false
    $buttonDown = $false

    Move-Pointer $bodyX $bodyY
    Set-LeftButton $true
    $buttonDown = $true
    $dragX = [int][Math]::Ceiling(5*$scale)
    Move-Pointer ($bodyX + $dragX) $bodyY
    $after = Get-ClientOrigin
    Assert ($after.X -eq $origin.X + $dragX -and $after.Y -eq $origin.Y) 'At the first physical pixel at or above 5 logical pixels, the window moves'
    Move-Pointer $bodyX $bodyY
    Set-LeftButton $false
    $buttonDown = $false
    $after = Get-ClientOrigin
    Assert ($after.X -eq $origin.X -and $after.Y -eq $origin.Y) 'Returning to the press coordinate returns the window'

    Move-Pointer ($origin.X + [int](27*$scale)) $bodyY
    Set-LeftButton $true
    $buttonDown = $true
    Move-Pointer ($origin.X + [int](24*$scale)) $bodyY
    Set-LeftButton $false
    $buttonDown = $false

    Move-Pointer $bodyX $bodyY
    Set-LeftButton $true
    $buttonDown = $true
    Press-Key 0x09 -Alt
    Wait-Desktop 200
    Assert ([LumiDesktopTest]::GetForegroundWindow() -ne $window) 'Alt+Tab takes focus away while a press is pending'
    Set-LeftButton $false
    $buttonDown = $false

    foreach ($sideX in 'Left','Right') {
        foreach ($sideY in 'Top','Bottom') {
            $origin = Get-ClientOrigin
            Move-Pointer ($origin.X + [int](38*$scale)) ($origin.Y + [int](64*$scale))
            Set-LeftButton $true
            $buttonDown = $true
            $targetX = if ($sideX -eq 'Left') { $bounds.Left } else { $bounds.Right - 1 }
            $targetY = if ($sideY -eq 'Top') { $bounds.Top } else { $bounds.Bottom - 1 }
            Move-Pointer $targetX $targetY
            Set-LeftButton $false
            $buttonDown = $false
            $after = Get-ClientOrigin
            $expectedX = if ($sideX -eq 'Left') { $work.Left } else { $work.Right - $size.Right }
            $expectedY = if ($sideY -eq 'Top') { $work.Top } else { $work.Bottom - $size.Bottom }
            Assert ($after.X -eq $expectedX -and $after.Y -eq $expectedY) "$sideY $sideX corner at $($after.X),$($after.Y), expected $expectedX,$expectedY"
        }
    }
    Press-Key 0x1B
    if (!$process.WaitForExit(3000)) { throw 'Escape did not close Lumi' }
    $log = $output.GetAwaiter().GetResult()
    $log | Set-Content -LiteralPath (Join-Path $Checkpoint "input-app-$dpi.log")
    $errors.GetAwaiter().GetResult()
    ($log -split "\r?\n") | Where-Object { $_ -match '^(Work area:|Completed pet clicks:|Drag began|Gesture cancelled|raylib|Closed)' }
    $expectedWork = "Work area: $($work.X) $($work.Y) $($work.Width) $($work.Height);"
    Assert ($log.Contains($expectedWork)) 'Raylib work-area probe matches the native primary work rectangle'
    Assert ([regex]::Matches($log, 'Completed pet clicks:').Count -eq 1) 'Only the 4-pixel inside release counts, even after margin, outside release, focus loss and drag'
    Assert ([regex]::Matches($log, 'Drag began').Count -eq 5) 'The threshold and four corner gestures each begin one drag'
    Assert ($log.Contains('Gesture cancelled on focus loss.')) 'Focus loss cancels the pressed gesture'
    Assert ($process.ExitCode -eq 0 -and $log -match 'Closed after [1-9][0-9]* frames') 'Escape exits cleanly after the input tests'
} finally {
    if ($buttonDown) { Set-LeftButton $false }
    if ($null -ne $process) {
        if (!$process.HasExited -and $window -ne [IntPtr]::Zero) {
            [void][LumiDesktopTest]::PostMessage($window, 0x10, [UIntPtr]::Zero, [IntPtr]::Zero)
            [void]$process.WaitForExit(2000)
        }
        if ($process.HasExited) {
            $diagnostic = $output.GetAwaiter().GetResult()
            Set-Content -LiteralPath (Join-Path $Checkpoint "last-input-app-$ExpectedDpi.log") -Value $diagnostic
            $errors.GetAwaiter().GetResult()
        }
        $process.Dispose()
    }
    $backdrop.Dispose()
    if ($canRestore) { [void][LumiDesktopTest]::SetCursorPos($cursor.X, $cursor.Y) }
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($previousDpi)
}
