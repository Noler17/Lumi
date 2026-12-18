param(
    [int]$ExpectedDpi = 144,
    [string]$ExecutablePath = (Join-Path $PSScriptRoot '../../Lumi.exe'),
    [switch]$Demo,
    [switch]$WarningOnly,
    [switch]$GroundRoute
)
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
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr window, System.Text.StringBuilder title, int capacity);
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
    Wait-Desktop 125
    [LumiDesktopTest]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 90
    [LumiDesktopTest]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 150
}

function Press-Key([byte]$Key, [switch]$Alt) {
    if ($window -ne [IntPtr]::Zero -and [LumiDesktopTest]::IsWindowVisible($window) -and
        [LumiDesktopTest]::GetForegroundWindow() -ne $window) {
        [void][LumiDesktopTest]::SetForegroundWindow($window)
        Wait-Desktop 85
        if ([LumiDesktopTest]::GetForegroundWindow() -ne $window) {
            $focusedOrigin = Get-ClientOrigin
            Click-Point ($focusedOrigin.X + [int](9*$scale)) ($focusedOrigin.Y + [int](9*$scale))
        }
        if ([LumiDesktopTest]::GetForegroundWindow() -ne $window) { throw 'Lumi lost focus before keyboard input' }
    }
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
function Wait-View([string]$Name) {
    $title = if ($Name -eq 'Pet') { 'Lumi' } else { "Lumi | $Name" }
    $actual = [Text.StringBuilder]::new(128)
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        Wait-Desktop 35
        [void][LumiDesktopTest]::GetWindowText($window,$actual,$actual.Capacity)
    } while ($actual.ToString() -ne $title -and $timer.Elapsed.TotalSeconds -lt 2.5)
    if ($actual.ToString() -ne $title) { throw "Lumi did not reach the $Name view ($actual)" }
    Wait-Desktop 110
    if ([LumiDesktopTest]::GetForegroundWindow() -ne $window) {
        $activeOrigin = Get-ClientOrigin
        $targetX = if ($Name -eq 'Pet') { 64 } else { 105 }
        Click-Point ($activeOrigin.X + [int]($targetX*$scale)) ($activeOrigin.Y + [int](61*$scale))
        if ([LumiDesktopTest]::GetForegroundWindow() -ne $window) { throw "The $Name view could not receive keyboard focus" }
    }
}
try {
    $fixturePoint = [LumiDesktopTest+Point]::new()
    if (!$GroundRoute) {
        $backdrop.TopMost = $true
        $backdrop.Show()
        Wait-Desktop 200
        [void][LumiDesktopTest]::ClientToScreen($backdrop.Handle, [ref]$fixturePoint)
        for ($attempt = 0; $attempt -lt 3 -and [LumiDesktopTest]::GetForegroundWindow() -ne $backdrop.Handle; $attempt++) {
            $backdrop.Activate()
            [void][LumiDesktopTest]::SetForegroundWindow($backdrop.Handle)
            Click-Point ($fixturePoint.X + 20) ($fixturePoint.Y + 20)
        }
        $backdrop.TopMost = $false
        Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $backdrop.Handle) 'Backdrop starts focused'
    }
    $screen = [Windows.Forms.Screen]::PrimaryScreen
    $work = $screen.WorkingArea
    $bounds = $screen.Bounds
    $start = [Diagnostics.ProcessStartInfo]::new((Resolve-Path -LiteralPath $ExecutablePath).Path)
    $saveRoot = Join-Path ([IO.Path]::GetTempPath()) ('lumi-release-' + [guid]::NewGuid())
    $saveDirectory = Join-Path $saveRoot 'Lumi'
    New-Item -ItemType Directory -Path $saveDirectory -Force | Out-Null
    $saveFile = Join-Path $saveDirectory 'pet_save.txt'
    if ($Demo) { Set-Content -LiteralPath $saveFile -Value 'LUMI 1 80 60 100 50' -Encoding ascii }
    if ($GroundRoute) { Set-Content -LiteralPath $saveFile -Value 'LUMI 1 0 60 100 50' -Encoding ascii }
    $start.Environment['LOCALAPPDATA'] = $saveRoot
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $process = [Diagnostics.Process]::Start($start)
    $output = $process.StandardOutput.ReadToEndAsync()
    $errors = $process.StandardError.ReadToEndAsync()
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $focusStayed = $true
    do {
        Wait-Desktop 25
        $process.Refresh()
        $window = $process.MainWindowHandle
        if (!$GroundRoute -and [LumiDesktopTest]::GetForegroundWindow() -ne $backdrop.Handle) { $focusStayed = $false }
    } while (-not [LumiDesktopTest]::IsWindowVisible($window) -and !$process.HasExited -and $timer.Elapsed.TotalSeconds -lt 8)
    [uint32]$owner = 0
    [void][LumiDesktopTest]::GetWindowThreadProcessId($window, [ref]$owner)
    Assert ($owner -eq $process.Id -and [LumiDesktopTest]::IsWindowVisible($window)) "Lumi opens a visible window (process $($process.Id), window $window, owner $owner)"
    if (!$GroundRoute) {
        Assert ($focusStayed -and [LumiDesktopTest]::GetForegroundWindow() -eq $backdrop.Handle) 'Calibration and launch preserve foreground focus'
    }

    $dpi = [LumiDesktopTest]::GetDpiForWindow($window)
    $scale = $dpi / 96.0
    $size = [LumiDesktopTest+Rect]::new()
    [void][LumiDesktopTest]::GetClientRect($window, [ref]$size)
    "OBSERVED  Windows DPI $dpi, work $($work.X) $($work.Y) $($work.Width) $($work.Height), client $($size.Right) $($size.Bottom)"
    Assert ($dpi -eq $ExpectedDpi) "Windows reports DPI $ExpectedDpi"
    Assert ($size.Right -eq 128*$scale -and $size.Bottom -eq 128*$scale) 'A 128-logical-pixel overlay has the expected native dimensions'

    if ($GroundRoute) {
        $groundY = $work.Bottom - $size.Bottom
        $origin = Get-ClientOrigin
        Assert ($origin.Y -eq $groundY) 'Lumi starts flush with the bottom of the usable desktop'
        if ($cursor.Y -ge $groundY - $size.Bottom) {
            Move-Pointer ($work.Left + $work.Width/2) ($work.Top + $work.Height/2)
        }
        $watch = [Diagnostics.Stopwatch]::StartNew()
        do {
            Wait-Desktop 65
            $current = Get-ClientOrigin
            if ($current.Y -ne $groundY) { throw 'Lumi left the ground route during normal walking' }
        } while ([Math]::Abs($current.X - $origin.X) -lt 12 -and $watch.Elapsed.TotalSeconds -lt 45)
        Assert ([Math]::Abs($current.X - $origin.X) -ge 12) 'Lumi walks horizontally above the taskbar'
        # Wait for a rest so the test move does not race the app's movement loop.
        $still = [Diagnostics.Stopwatch]::StartNew()
        $watch.Restart()
        do {
            $lastX = $current.X
            Wait-Desktop 60
            $current = Get-ClientOrigin
            if ($current.X -ne $lastX) { $still.Restart() }
        } while ($still.ElapsedMilliseconds -lt 250 -and $watch.Elapsed.TotalSeconds -lt 8)
        Assert ($still.ElapsedMilliseconds -ge 250) 'Lumi rests between walks'
        $raised = $groundY - [int](96*$scale)
        Assert ([LumiDesktopTest]::SetWindowPos($window,[IntPtr]::Zero,$origin.X,$raised,0,0,0x15)) 'Windows accepted the raised test position'
        Wait-Desktop 80
        $aboveGround = Get-ClientOrigin
        Assert ($aboveGround.Y -lt $groundY - [int](48*$scale)) "Observed the pet above the walking route (y $($aboveGround.Y), ground $groundY)"
        $watch.Restart()
        do {
            Wait-Desktop 65
            $current = Get-ClientOrigin
            if ($current.Y -gt $groundY) { throw 'Lumi moved into the taskbar area' }
        } while ($current.Y -lt $groundY -and $watch.Elapsed.TotalSeconds -lt 45)
        Assert ($current.Y -eq $groundY) 'Lumi returns to the ground after being moved higher up'
        Assert ([LumiDesktopTest]::PostMessage($window,0x10,[UIntPtr]::Zero,[IntPtr]::Zero) -and $process.WaitForExit(3000)) 'Lumi closes after the ground-route test'
        $log = $output.GetAwaiter().GetResult()
        Assert ($process.ExitCode -eq 0 -and $log.Contains('Saved: exit.')) 'Lumi saved successfully after the movement test'
        return
    }

    Wait-Desktop 260
    $origin = Get-ClientOrigin
    if ($Demo) {
        Move-Pointer ($fixturePoint.X + 15) ($fixturePoint.Y + 15)
        $watch = [Diagnostics.Stopwatch]::StartNew()
        do {
            Wait-Desktop 100
            $current = Get-ClientOrigin
        } while ($current.X -eq $origin.X -and $current.Y -eq $origin.Y -and $watch.Elapsed.TotalSeconds -lt 45)
        Assert ($current.X -ne $origin.X -or $current.Y -ne $origin.Y) 'Release Lumi moves its actual window on the desktop'
        $origin = $current
    }
    Click-Point ($origin.X + [int](64*$scale)) ($origin.Y + [int](61*$scale))
    Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $window) 'Focused Lumi receives release controls'
    Press-Key 0x52
    if ($Demo) {
        $startDrag = Get-ClientOrigin
        $bodyX = $startDrag.X + [int](64*$scale)
        $bodyY = $startDrag.Y + [int](61*$scale)
        Move-Pointer $bodyX $bodyY
        Move-Pointer ($bodyX + 1) $bodyY
        Set-LeftButton $true
        $buttonDown = $true
        Move-Pointer ($bodyX + 41) ($bodyY + 27)
        Set-LeftButton $false
        $buttonDown = $false
        $afterDrag = Get-ClientOrigin
        Assert ($afterDrag.X -eq $startDrag.X + 40 -and $afterDrag.Y -eq $startDrag.Y + 27) 'Reduced motion preserves real desktop dragging'
        Press-Key 0x20
        Wait-Desktop 100
        $pixels = Read-WindowPixels (Get-ClientOrigin) $size 'demo-hungry.png'
        $pixels.Dispose()
        Press-Key 0x4D
        Wait-View 'Menu'
        Press-Key 0x0D
        Wait-View 'Pet'
        Wait-Desktop 2700
        Press-Key 0x4D
        Wait-View 'Menu'
        $panel = Get-ClientOrigin
        $panelSize = [LumiDesktopTest+Rect]::new()
        [void][LumiDesktopTest]::GetClientRect($window,[ref]$panelSize)
        Click-Point ($panel.X + [int](150*$scale)) ($panel.Y + [int](211*$scale))
        Wait-View 'Stats'
        $pixels = Read-WindowPixels $panel $panelSize 'demo-fed-stats.png'
        $pixels.Dispose()
        Press-Key 0x1B
        Wait-View 'Menu'
        Click-Point ($panel.X + [int](150*$scale)) ($panel.Y + [int](251*$scale))
        Wait-View 'Games'
        Click-Point ($panel.X + [int](150*$scale)) ($panel.Y + [int](196*$scale))
        Wait-View 'Rock-Paper-Scissors'
        Click-Point ($panel.X + [int](150*$scale)) ($panel.Y + [int](108*$scale))
        Wait-Desktop 150
        $pixels = Read-WindowPixels $panel $panelSize 'demo-game-result.png'
        $pixels.Dispose()
        Press-Key 0x1B
        Wait-View 'Games'
        Press-Key 0x1B
        Wait-View 'Menu'
        Click-Point ($panel.X + [int](150*$scale)) ($panel.Y + [int](288*$scale))
        if (!$process.WaitForExit(3000)) { throw 'Menu Exit did not close the demonstration' }
        $log = $output.GetAwaiter().GetResult()
        Set-Content -LiteralPath (Join-Path $Checkpoint 'release-demo-app.log') -Value $log
        $score = [regex]::Match($log,'Round: (Win|Draw|Loss)').Groups[1].Value
        $expected = @{Win=70;Draw=60;Loss=57}[$score]
        $record = (Get-Content -LiteralPath $saveFile -Raw).Trim()
        Assert ($log.Contains('Reaction: Snack time?') -and $log.Contains('Needs: 55 60 100 53') -and $log.Contains('Saved: exit.') -and $record -eq "LUMI 1 55 $expected 100 53") 'The release demo shows hunger, a 25-point Feed, one game result, and Menu Exit saves those values'
        $process.Dispose()
        $process = [Diagnostics.Process]::Start($start)
        $output = $process.StandardOutput.ReadToEndAsync()
        $errors = $process.StandardError.ReadToEndAsync()
        $timer.Restart()
        do {
            Wait-Desktop 60
            $process.Refresh()
            $window = $process.MainWindowHandle
        } while (-not [LumiDesktopTest]::IsWindowVisible($window) -and !$process.HasExited -and $timer.Elapsed.TotalSeconds -lt 8)
        Assert ([LumiDesktopTest]::IsWindowVisible($window)) 'The restarted Lumi opens a visible window'
        $pet = Get-ClientOrigin
        Click-Point ($pet.X + [int](8*$scale)) ($pet.Y + [int](8*$scale))
        Press-Key 0x1B
        if (!$process.WaitForExit(3000)) { throw 'Relaunched demo did not exit' }
        $reopened = $output.GetAwaiter().GetResult()
        Set-Content -LiteralPath (Join-Path $Checkpoint 'release-demo-restart.log') -Value $reopened
        Assert ($reopened -match "Load: primary\.\s+Needs: 55 $expected 100 53") 'Reopening the release restores the exact demonstration stats'
        return
    }

    $lock = $null
    if ($WarningOnly) {
        [void][LumiDesktopTest]::SetWindowPos($window,[IntPtr]::Zero,
            ($work.Right - $size.Right),($work.Bottom - $size.Bottom),0,0,0x15)
        Wait-Desktop 160
    }
    foreach ($sideX in $(if (!$WarningOnly) { 'Left','Right' })) {
        foreach ($sideY in 'Top','Bottom') {
            $expectedX = if ($sideX -eq 'Left') { $work.Left } else { $work.Right - $size.Right }
            $expectedY = if ($sideY -eq 'Top') { $work.Top } else { $work.Bottom - $size.Bottom }
            # Place a known physical starting point. Drag threshold and capture have their own harness.
            if (![LumiDesktopTest]::SetWindowPos($window,[IntPtr]::Zero,$expectedX,$expectedY,0,0,0x15)) {
                throw "Unable to set the $sideY $sideX test starting position"
            }
            Wait-Desktop 160
            $petCorner = Get-ClientOrigin
            Assert ($petCorner.X -eq $expectedX -and $petCorner.Y -eq $expectedY) "$sideY $sideX exact pet origin"
            Click-Point ($petCorner.X + [int](64*$scale)) ($petCorner.Y + [int](61*$scale))
            Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $window) "$sideY $sideX pet has keyboard focus"
            Press-Key 0x20
            Wait-Desktop 80
            $afterEffect = Get-ClientOrigin
            Assert ($afterEffect.X -eq $petCorner.X -and $afterEffect.Y -eq $petCorner.Y) "$sideY $sideX spell stays in the pet window"
            Press-Key 0x4D
            Wait-View 'Menu'
            $panel = Get-ClientOrigin
            $panelSize = [LumiDesktopTest+Rect]::new()
            [void][LumiDesktopTest]::GetClientRect($window,[ref]$panelSize)
            Assert ($panelSize.Right -eq 344*$scale -and $panelSize.Bottom -eq 376*$scale -and $panel.X -ge $work.Left -and $panel.Y -ge $work.Top -and $panel.X + $panelSize.Right -le $work.Right -and $panel.Y + $panelSize.Bottom -le $work.Bottom) "$sideY $sideX panel is within the work area"

            $middle = $panel.X + [int](150*$scale)
            Click-Point $middle ($panel.Y + [int](212*$scale))
            Wait-View 'Stats'
            Press-Key 0x1B
            Wait-View 'Menu'
            Click-Point $middle ($panel.Y + [int](252*$scale))
            Wait-View 'Games'
            foreach ($labelAndRow in 'Tic-Tac-Toe,106','Guess the Number,150','Rock-Paper-Scissors,194','Memory Match,238') {
                $label,$row = $labelAndRow.Split(',')
                Click-Point $middle ($panel.Y + [int]([int]$row*$scale))
                Wait-View $label
                $thisPanel = Get-ClientOrigin
                $thisSize = [LumiDesktopTest+Rect]::new()
                [void][LumiDesktopTest]::GetClientRect($window,[ref]$thisSize)
                Assert ($thisPanel.X -eq $panel.X -and $thisPanel.Y -eq $panel.Y -and $thisSize.Right -eq $panelSize.Right -and $thisSize.Bottom -eq $panelSize.Bottom) "$sideY $sideX $label retains the tested panel bounds"
                if ($sideX -eq 'Right' -and $sideY -eq 'Bottom') {
                    $pixels = Read-WindowPixels $thisPanel $thisSize "release-game-$row-$dpi.png"
                    $pixels.Dispose()
                }
                Press-Key 0x1B
                Wait-View 'Games'
            }
            Press-Key 0x1B
            Wait-View 'Menu'
            Press-Key 0x1B
            Wait-View 'Pet'
            $restored = Get-ClientOrigin
            Assert ($restored.X -eq $petCorner.X -and $restored.Y -eq $petCorner.Y) "$sideY $sideX return restores the pet exactly"
        }
    }

    $lock = [IO.File]::Open(($saveFile + '.lock'),'OpenOrCreate','ReadWrite','None')
    if (![LumiDesktopTest]::PostMessage($window,0x10,[UIntPtr]::Zero,[IntPtr]::Zero)) {
        throw 'Windows did not deliver the native close request'
    }
    Wait-View 'Save problem'
    $warning = Get-ClientOrigin
    $warningSize = [LumiDesktopTest+Rect]::new()
    [void][LumiDesktopTest]::GetClientRect($window,[ref]$warningSize)
    Assert ($warningSize.Right -eq 344*$scale -and $warning.X + $warningSize.Right -le $work.Right -and $warning.Y + $warningSize.Bottom -le $work.Bottom) 'The save warning fits at the bottom-right corner with the same button sizes'
    $pixels = Read-WindowPixels $warning $warningSize "release-warning-$dpi.png"
    $pixels.Dispose()
    $lock.Dispose()
    $lock = $null
    Click-Point ($warning.X + [int](145*$scale)) ($warning.Y + [int](245*$scale))
    if (!$process.WaitForExit(3000)) { throw 'Release did not exit after retry' }
    $log = $output.GetAwaiter().GetResult()
    $name = if ($WarningOnly) { "release-warning-app-$dpi.log" } else { "release-panels-app-$dpi.log" }
    Set-Content -LiteralPath (Join-Path $Checkpoint $name) -Value $log
    foreach ($title in $(if (!$WarningOnly) { 'Stats','Games','Tic-Tac-Toe','Guess the Number','Rock-Paper-Scissors','Memory Match' })) {
        $visits = if ($title -eq 'Games') { 20 } else { 4 }
        Assert ([regex]::Matches($log, "Screen: $([regex]::Escape($title))\r?\n").Count -eq $visits) "$title actually opened at all four corners"
    }
    Assert ($process.ExitCode -eq 0 -and $log.Contains('Save failed: exit.') -and $log.Contains('Saved: exit.')) 'The release retries the failed save and exits successfully'
} finally {
    if ($buttonDown) { Set-LeftButton $false }
    if ($lock) { $lock.Dispose() }
    if ($null -ne $process) {
            if (!$process.HasExited) {
                [void][LumiDesktopTest]::PostMessage($window,0x10,[UIntPtr]::Zero,[IntPtr]::Zero)
                if (!$process.WaitForExit(1500)) { $process.Kill(); $process.WaitForExit() }
            }
        Set-Content -LiteralPath (Join-Path $Checkpoint "release-last-app-$ExpectedDpi.log") -Value $output.GetAwaiter().GetResult()
        $process.Dispose()
    }
    $backdrop.Dispose()
    if ($canRestore) { [void][LumiDesktopTest]::SetCursorPos($cursor.X, $cursor.Y) }
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($previousDpi)
}
