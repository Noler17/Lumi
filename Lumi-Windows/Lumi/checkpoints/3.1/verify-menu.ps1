param([int]$ExpectedDpi = 144, [switch]$SleepingFixture)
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
    $exe = if ($SleepingFixture) { 'Lumi-3.1-sleep-fixture.exe' } else { 'Lumi-3.1.exe' }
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
    if ($SleepingFixture) { Press-Key 0x20 }
    Press-Key 0x50
    $origin = Get-ClientOrigin
    Move-Pointer ($origin.X + [int](64*$scale)) ($origin.Y + [int](60*$scale))
    [LumiDesktopTest]::mouse_event(8, 0, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 70
    [LumiDesktopTest]::mouse_event(16, 0, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 300
    $panel = Get-ClientOrigin
    $panelSize = [LumiDesktopTest+Rect]::new()
    [void][LumiDesktopTest]::GetClientRect($window, [ref]$panelSize)
    Assert ($panelSize.Right -eq 344*$scale -and $panelSize.Bottom -eq 376*$scale) 'Right press opens the menu panel'
    $mint = [Drawing.Color]::FromArgb(154,245,218).ToArgb()
    $pixels = Read-WindowPixels $panel $panelSize "paused-menu-$ExpectedDpi.png"
    try {
        Assert ($pixels.GetPixel([int](310*$scale),[int](211*$scale)).ToArgb() -eq $mint) 'Show Stats has a visible focus marker and the opening click triggers no item'
    } finally { $pixels.Dispose() }

    [LumiDesktopTest]::keybd_event(0x10,0,0,[UIntPtr]::Zero)
    Press-Key 0x09
    [LumiDesktopTest]::keybd_event(0x10,0,2,[UIntPtr]::Zero)
    Wait-Desktop 100
    $pixels = Read-WindowPixels $panel $panelSize "reverse-focus-$ExpectedDpi.png"
    try {
        Assert ($pixels.GetPixel([int](310*$scale),[int](287*$scale)).ToArgb() -eq $mint) 'Shift+Tab wraps to Exit and skips disabled items'
    } finally { $pixels.Dispose() }
    Press-Key 0x09
    Press-Key 0x0D
    Wait-Desktop 150
    $pixels = Read-WindowPixels $panel $panelSize "paused-stats-$ExpectedDpi.png"
    $pixels.Dispose()
    Press-Key 0x1B

    Move-Pointer ($panel.X + [int](125*$scale)) ($panel.Y + [int](211*$scale))
    Set-LeftButton $true
    $buttonDown = $true
    Press-Key 0x09 -Alt
    Wait-Desktop 160
    Assert ([LumiDesktopTest]::GetForegroundWindow() -ne $window) 'Alt+Tab removes focus while a menu button is pressed'
    Set-LeftButton $false
    $buttonDown = $false
    Click-Point ($panel.X + [int](150*$scale)) ($panel.Y + [int](64*$scale))
    Press-Key 0x1B
    $pet = Get-ClientOrigin
    Assert ($pet.X -eq $origin.X -and $pet.Y -eq $origin.Y) 'Escape closes Menu and restores the exact pet position'

    foreach ($sideX in 'Left','Right') {
        foreach ($sideY in 'Top','Bottom') {
            $pet = Get-ClientOrigin
            Move-Pointer ($pet.X + [int](64*$scale)) ($pet.Y + [int](60*$scale))
            Set-LeftButton $true
            $buttonDown = $true
            Move-Pointer ($pet.X + [int](44*$scale)) ($pet.Y + [int](50*$scale))
            $targetX = if ($sideX -eq 'Left') { $bounds.Left } else { $bounds.Right - 1 }
            $targetY = if ($sideY -eq 'Top') { $bounds.Top } else { $bounds.Bottom - 1 }
            Move-Pointer $targetX $targetY
            Set-LeftButton $false
            $buttonDown = $false
            $atEdge = Get-ClientOrigin
            $expectedX = if ($sideX -eq 'Left') { $work.Left } else { $work.Right - $size.Right }
            $expectedY = if ($sideY -eq 'Top') { $work.Top } else { $work.Bottom - $size.Bottom }
            Assert ($atEdge.X -eq $expectedX -and $atEdge.Y -eq $expectedY) "$sideY $sideX pet is at the expected corner"
            Press-Key 0x4D
            Wait-Desktop 110
            $panel = Get-ClientOrigin
            Assert ($panel.X -ge $work.Left -and $panel.Y -ge $work.Top -and $panel.X + $panelSize.Right -le $work.Right -and $panel.Y + $panelSize.Bottom -le $work.Bottom) "$sideY $sideX menu fits inside the work area"
            Click-Point ($panel.X + [int](145*$scale)) ($panel.Y + [int](211*$scale))
            Press-Key 0x1B
            Wait-Desktop 100
            Press-Key 0x1B
            $restored = Get-ClientOrigin
            Assert ($restored.X -eq $atEdge.X -and $restored.Y -eq $atEdge.Y) "$sideY $sideX nested Back restores both coordinates"
        }
    }
    Press-Key 0x73 -Alt
    if (!$process.WaitForExit(3000)) { throw 'Alt+F4 did not close Lumi' }
    $log = $output.GetAwaiter().GetResult()
    $screenPath = [regex]::Matches($log,'(?m)^Screen: (.+)') | ForEach-Object { $_.Groups[1].Value.Trim() }
    "OBSERVED  $($screenPath -join ', ')"
    Assert (($screenPath -join ',') -eq ('Menu,Stats,Menu,Pet,'*5).TrimEnd(',')) 'Opening, keyboard, mouse and nested Back each perform one expected action'
    if ($SleepingFixture) {
        Assert ($log.Contains('Reaction: Zzz...')) 'The forced sleeping state is confirmed before opening the menu'
    }
    Assert ($process.ExitCode -eq 0) 'Alt+F4 exits after menu navigation'
} finally {
    if ($buttonDown) { Set-LeftButton $false }
    if ($null -ne $process) {
        if (!$process.HasExited -and $window -ne [IntPtr]::Zero) {
            [void][LumiDesktopTest]::PostMessage($window, 0x10, [UIntPtr]::Zero, [IntPtr]::Zero)
            [void]$process.WaitForExit(2000)
        }
        if ($process.HasExited) {
            Set-Content -LiteralPath (Join-Path $Checkpoint "menu-app-$ExpectedDpi.log") -Value $output.GetAwaiter().GetResult()
            $errors.GetAwaiter().GetResult()
        }
        $process.Dispose()
    }
    $backdrop.Dispose()
    if ($canRestore) { [void][LumiDesktopTest]::SetCursorPos($cursor.X, $cursor.Y) }
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($previousDpi)
}
