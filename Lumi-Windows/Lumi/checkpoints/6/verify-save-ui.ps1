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


$Checkpoint = $PSScriptRoot
$previousDpi = [LumiDesktopTest]::SetThreadDpiAwarenessContext([IntPtr](-4))
$cursor = [LumiDesktopTest+Point]::new()
$restoreCursor = [LumiDesktopTest]::GetCursorPos([ref]$cursor)
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('lumi-ui-saves-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $testRoot | Out-Null
$script:active = $null
$script:window = [IntPtr]::Zero
$lock = $null

function Open-Lumi([string]$Label, [string]$Local, [string]$Working = $Checkpoint, [switch]$ClockFixture) {
    $exe = if ($ClockFixture) { 'Lumi-6-clock-fixture.exe' } else { 'Lumi-Stage-6.exe' }
    $start = [Diagnostics.ProcessStartInfo]::new((Join-Path $Checkpoint $exe))
    $start.WorkingDirectory = $Working
    $start.Environment['LOCALAPPDATA'] = $Local
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $process = [Diagnostics.Process]::Start($start)
    $script:active = @{
        label = $Label; process = $process
        stdout = $process.StandardOutput.ReadToEndAsync()
        stderr = $process.StandardError.ReadToEndAsync()
    }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        Wait-Desktop 35
        $script:window = [LumiDesktopTest]::FindWindow('GLFW30', 'Lumi | Desktop test')
    } while (![LumiDesktopTest]::IsWindowVisible($window) -and !$process.HasExited -and $timer.Elapsed.TotalSeconds -lt 5)
    [uint32]$owner = 0
    [void][LumiDesktopTest]::GetWindowThreadProcessId($window, [ref]$owner)
    Assert ($owner -eq $process.Id -and [LumiDesktopTest]::IsWindowVisible($window)) "$Label opens"
}

function Focus-Lumi {
    $origin = Get-ClientOrigin
    $scale = [LumiDesktopTest]::GetDpiForWindow($window)/96.0
    Click-Point ($origin.X + [int](8*$scale)) ($origin.Y + [int](8*$scale))
    Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $window) 'Lumi accepts keyboard focus'
}

function Collect-Lumi {
    $test = $script:active
    if (!$test.process.WaitForExit(4000)) { throw "$($test.label) stayed open" }
    $log = $test.stdout.GetAwaiter().GetResult()
    $log | Set-Content -LiteralPath (Join-Path $Checkpoint "save-$($test.label).log")
    if ($test.process.ExitCode -ne 0) { throw "$($test.label) exited with $($test.process.ExitCode): $($test.stderr.GetAwaiter().GetResult())" }
    $test.process.Dispose()
    $script:active = $null
    $script:window = [IntPtr]::Zero
    $log
}

function File-Equals([string]$Path, [string]$Record) {
    (Test-Path -LiteralPath $Path -PathType Leaf) -and (Get-Content -LiteralPath $Path -Raw).Trim() -eq $Record
}

function Wait-Warning {
    $size = [LumiDesktopTest+Rect]::new()
    Wait-Desktop 250
    [void][LumiDesktopTest]::GetClientRect($window, [ref]$size)
    $scale = [LumiDesktopTest]::GetDpiForWindow($window)/96.0
    if ($size.Right -ne 344*$scale) { throw 'Save failure did not open a full warning panel' }
    return $size
}

try {
    $normal = Join-Path $testRoot 'normal'
    $primary = Join-Path $normal 'Lumi/pet_save.txt'
    New-Item -ItemType Directory -Path $normal | Out-Null
    Open-Lumi 'new' $normal
    Focus-Lumi
    Press-Key 0x52
    Press-Key 0x4D
    Press-Key 0x0D
    Press-Key 0x1B
    $log = Collect-Lumi
    Assert ($log.Contains('Load: defaults.') -and (File-Equals $primary 'LUMI 1 0 75 80 52')) 'First launch uses defaults and saves the exact Feed result'

    (Get-Item -LiteralPath $primary).LastWriteTime = (Get-Date).AddDays(-1)
    Open-Lumi 'demo-restart' $normal $testRoot
    Focus-Lumi
    Press-Key 0x52
    Press-Key 0x44
    Wait-Desktop 3330
    Press-Key 0x73 -Alt
    $log = Collect-Lumi
    Assert ($log -match 'Load: primary\.\s+Needs: 0 75 80 52' -and $log -match 'Needs: 1 ' -and (File-Equals $primary 'LUMI 1 0 75 80 52')) 'A dated save loads unchanged from a different working folder and demo exit saves the normal snapshot'

    Set-Content -LiteralPath $primary -Value 'LUMI 1 5' -Encoding ascii
    Open-Lumi 'recovered' $normal
    Focus-Lumi
    Press-Key 0x1B
    $log = Collect-Lumi
    Assert ($log -match 'Load: backup\.\s+Needs: 0 75 80 52' -and (File-Equals $primary 'LUMI 1 0 75 80 52') -and (File-Equals ($primary + '.bak') 'LUMI 1 0 75 80 52')) 'A truncated primary recovers without replacing the good backup'

    Set-Content -LiteralPath $primary -Value 'LUMI 2 custom future record' -Encoding ascii
    Open-Lumi 'read-only' $normal
    Focus-Lumi
    Press-Key 0x1B
    $null = Wait-Warning
    Press-Key 0x0D
    $log = Collect-Lumi
    Assert ($log.Contains('Load: read-only.') -and $log.Contains('Save skipped.') -and (File-Equals $primary 'LUMI 2 custom future record')) 'A newer slot permits explicit exit without changing the original bytes'

    $failure = Join-Path $testRoot 'failure'
    New-Item -ItemType Directory -Path (Join-Path $failure 'Lumi') | Out-Null
    $primary = Join-Path $failure 'Lumi/pet_save.txt'
    Set-Content -LiteralPath $primary -Value 'LUMI 1 20 60 80 50' -Encoding ascii
    Open-Lumi 'exit-retry' $failure
    Focus-Lumi
    Press-Key 0x52
    Press-Key 0x4D
    $panel = Get-ClientOrigin
    $scale = [LumiDesktopTest]::GetDpiForWindow($window)/96.0
    Click-Point ($panel.X + [int](145*$scale)) ($panel.Y + [int](250*$scale))
    Press-Key 0x0D
    $lock = [IO.File]::Open(($primary + '.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    Press-Key 0x73 -Alt
    $panelSize = Wait-Warning
    $pixels = Read-WindowPixels (Get-ClientOrigin) $panelSize 'exit-warning.png'
    $pixels.Dispose()
    Press-Key 0x0D
    Wait-Desktop 150
    Press-Key 0x0D
    Press-Key 0x73 -Alt
    $null = Wait-Warning
    Assert (File-Equals $primary 'LUMI 1 20 60 80 50') 'Actual sharing failures leave the previous record intact'
    $lock.Dispose()
    $lock = $null
    Press-Key 0x0D
    $log = Collect-Lumi
    Assert ([regex]::Matches($log,'Round: Quit\.?(?:\r?\n)').Count -eq 1 -and [regex]::Matches($log,'Save failed: exit').Count -eq 3 -and $log.Contains('Saved: exit.')) 'Two failed Retry presses and a repeated close do not score the quit again'
    Assert ((File-Equals $primary 'LUMI 1 20 58 80 50') -and (File-Equals ($primary + '.bak') 'LUMI 1 20 60 80 50')) 'Successful retry writes the one-penalty record and keeps the previous contents in backup'
    Open-Lumi 'after-retry' $failure
    Focus-Lumi
    Press-Key 0x1B
    $log = Collect-Lumi
    Assert ($log -match 'Load: primary\.\s+Needs: 20 58 80 50') 'Restart loads exactly one quit penalty'

    $auto = Join-Path $testRoot 'auto'
    New-Item -ItemType Directory -Path $auto | Out-Null
    $autoFile = Join-Path $auto 'Lumi/pet_save.txt'
    Open-Lumi 'autosave-clock' $auto -ClockFixture
    Assert (!(Test-Path -LiteralPath $autoFile)) 'No autosave file before the configured 300-second boundary'
    Wait-Desktop 1220
    Assert (File-Equals $autoFile 'LUMI 1 20 75 80 50') 'The advanced-window-clock fixture writes at the autosave threshold'
    Focus-Lumi
    Press-Key 0x1B
    $log = Collect-Lumi
    Assert ($log -match '(?s)Saved: autosave\..*Saved: exit\.') 'The timer write occurs before exit'

    foreach ($example in 'continue', 'close') {
        $root = Join-Path $testRoot ('failed-auto-' + $example)
        New-Item -ItemType Directory -Path (Join-Path $root 'Lumi') | Out-Null
        $primary = Join-Path $root 'Lumi/pet_save.txt'
        Set-Content -LiteralPath $primary -Value 'LUMI 1 80 70 80 50' -Encoding ascii
        $lock = [IO.File]::Open(($primary + '.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
        Open-Lumi "autosave-$example" $root -ClockFixture
        Focus-Lumi
        Wait-Desktop 1270
        $null = Wait-Warning
        if ($example -eq 'close') {
            Press-Key 0x73 -Alt
            $null = Wait-Warning
        }
        Press-Key 0x09
        Press-Key 0x0D
        if ($example -eq 'continue') {
            Wait-Desktop 170
            $size = [LumiDesktopTest+Rect]::new()
            [void][LumiDesktopTest]::GetClientRect($window,[ref]$size)
            Assert ($size.Right -eq 128*$scale) 'Continue unsaved restores the previous pet view'
        }
        $lock.Dispose()
        $lock = $null
        if ($example -eq 'continue') { Press-Key 0x1B }
        $log = Collect-Lumi
        Assert ($log.Contains('Save failed: autosave.') -and $log.Contains('Save skipped.') -and (File-Equals $primary 'LUMI 1 80 70 80 50')) "Autosave warning can $example while retaining the previous values"
        if ($example -eq 'close') {
            Assert ($log -match '(?s)Save failed: autosave\..*Save failed: exit\..*Save skipped\.') 'Close during an autosave warning changes it into an exit request'
        }
    }
} finally {
    if ($lock) { $lock.Dispose() }
    if ($script:active) {
        $test = $script:active
        if (!$test.process.HasExited) { $test.process.Kill(); $test.process.WaitForExit() }
        $test.stdout.GetAwaiter().GetResult() | Set-Content -LiteralPath (Join-Path $Checkpoint "save-$($test.label)-incomplete.log")
        $test.process.Dispose()
    }
    if ($restoreCursor) { [void][LumiDesktopTest]::SetCursorPos($cursor.X,$cursor.Y) }
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($previousDpi)
}
