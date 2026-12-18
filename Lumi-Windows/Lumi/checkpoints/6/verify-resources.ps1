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
    [DllImport("user32.dll", SetLastError = true)] public static extern bool SetCursorPos(int x, int y);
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
    $moved = $false
    for ($attempt = 0; $attempt -lt 3 -and !$moved; $attempt++) {
        $moved = [LumiDesktopTest]::SetCursorPos($X, $Y)
        if (!$moved) {
            $cursorError = [Runtime.InteropServices.Marshal]::GetLastPInvokeError()
            Wait-Desktop 150
        }
    }
    if (!$moved) { throw "Windows could not place the test cursor at $X,$Y (error $cursorError)" }
    Wait-Desktop 120
    [LumiDesktopTest]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
    Wait-Desktop 90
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
$work = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('lumi-resource-' + [guid]::NewGuid())
$exe = (Resolve-Path (Join-Path $Checkpoint '../../Lumi.exe')).Path
$runs = @()
$samples = [Collections.Generic.List[object]]::new()

try {
    $states = @(
        @{Label='idle'; Save='LUMI 1 20 75 100 75'; X=80; Y=130},
        @{Label='sleep'; Save='LUMI 1 20 75 0 50'; X=430; Y=130},
        @{Label='game'; Save='LUMI 1 20 75 100 50'; X=780; Y=130}
    )
    foreach ($state in $states) {
        $local = Join-Path $testRoot $state.Label
        $directory = Join-Path $local 'Lumi'
        New-Item -ItemType Directory -Path $directory -Force | Out-Null
        $file = Join-Path $directory 'pet_save.txt'
        Set-Content -LiteralPath $file -Value $state.Save -Encoding ascii
        $config = [Diagnostics.ProcessStartInfo]::new($exe)
        $config.Environment['LOCALAPPDATA'] = $local
        $config.WorkingDirectory = $local
        $config.UseShellExecute = $false
        $config.RedirectStandardOutput = $true
        $config.RedirectStandardError = $true
        $process = [Diagnostics.Process]::Start($config)
        $run = [pscustomobject]@{
            Label = $state.Label; Process = $process; Directory = $directory; CPU = 0.0; Elapsed = 0.0
            Output = $process.StandardOutput.ReadToEndAsync(); ErrorLog = $process.StandardError.ReadToEndAsync()
        }
        $runs += $run
        $limit = [Diagnostics.Stopwatch]::StartNew()
        do {
            Wait-Desktop 45
            $process.Refresh()
            $window = $process.MainWindowHandle
        } while ($window -eq [IntPtr]::Zero -and !$process.HasExited -and $limit.Elapsed.TotalSeconds -lt 5)
        Assert ($window -ne [IntPtr]::Zero) "$($state.Label) release instance is visible"
        [void][LumiDesktopTest]::SetWindowPos($window, [IntPtr]::Zero, ($work.Left + $state.X), ($work.Top + $state.Y), 0, 0, 0x15)
        Wait-Desktop 120
        $origin = Get-ClientOrigin
        $scale = [LumiDesktopTest]::GetDpiForWindow($window)/96.0
        Click-Point ($origin.X + [int](8*$scale)) ($origin.Y + [int](8*$scale))
        Assert ([LumiDesktopTest]::GetForegroundWindow() -eq $window) "$($state.Label) instance can be configured with real input"
        if ($state.Label -eq 'sleep') {
            Press-Key 0x20
        } else {
            Press-Key 0x52
        }
        if ($state.Label -eq 'idle') {
            for ($i = 0; $i -lt 12; $i++) {
                Press-Key 0x20
                Wait-Desktop 250
            }
            Wait-Desktop 2500
        }
        if ($state.Label -eq 'game') {
            Press-Key 0x4D
            Wait-Desktop 160
            Assert ([LumiDesktopTest]::FindWindow('GLFW30','Lumi | Menu') -eq $window) 'The game instance opens Menu'
            $panel = Get-ClientOrigin
            Click-Point ($panel.X + [int](150*$scale)) ($panel.Y + [int](249*$scale))
            Assert ([LumiDesktopTest]::FindWindow('GLFW30','Lumi | Games') -eq $window) 'The game instance opens the selector'
            Click-Point ($panel.X + [int](150*$scale)) ($panel.Y + [int](239*$scale))
            Assert ([LumiDesktopTest]::FindWindow('GLFW30','Lumi | Memory Match') -eq $window) 'The game instance opens Memory Match'
            Press-Key 0x0D
        }
    }
    if ($restoreCursor) { [void][LumiDesktopTest]::SetCursorPos($cursor.X,$cursor.Y) }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    "Sampling three real, visible Windows processes for five minutes in parallel."
    "CPU is reported as a percentage of one logical processor."
    for ($minute = 0; $minute -le 5; $minute++) {
        while ($timer.Elapsed.TotalSeconds -lt 60*$minute) { Start-Sleep -Milliseconds 250 }
        foreach ($run in $runs) {
            $process = $run.Process
            $process.Refresh()
            if ($process.HasExited) { throw "$($run.Label) closed before minute $minute" }
            $elapsed = $timer.Elapsed.TotalSeconds
            $cpu = $process.TotalProcessorTime.TotalSeconds
            $cpuPercent = if ($minute) { 100*($cpu - $run.CPU)/($elapsed - $run.Elapsed) } else { $null }
            $run.CPU = $cpu
            $run.Elapsed = $elapsed
            $samples.Add([pscustomobject]@{
                Scenario=$run.Label; Minute=$minute; ElapsedSeconds=[Math]::Round($elapsed,2)
                CPUPercentOneCore=if ($null -ne $cpuPercent) { [Math]::Round($cpuPercent,2) }
                WorkingMiB=[Math]::Round($process.WorkingSet64 / 1MB,2)
                PrivateMiB=[Math]::Round($process.PrivateMemorySize64 / 1MB,2)
            })
            $samples[-1] | ConvertTo-Csv -NoTypeInformation | Select-Object -Skip 1
        }
        $samples | Export-Csv -LiteralPath (Join-Path $Checkpoint 'resource-samples.csv') -NoTypeInformation
    }

    foreach ($run in $runs) {
        $series = @($samples | Where-Object Scenario -eq $run.Label)
        $peakCPU = ($series.CPUPercentOneCore | Measure-Object -Maximum).Maximum
        $delta = [Math]::Round($series[-1].PrivateMiB - $series[0].PrivateMiB,2)
        $increases = 0
        for ($i = 1; $i -lt $series.Count; $i++) {
            if ($series[$i].PrivateMiB - $series[$i - 1].PrivateMiB -gt 0.12) { $increases++ }
        }
        Assert ($peakCPU -lt 30) "$($run.Label) peak minute CPU $peakCPU% of one core"
        Assert ($increases -lt 5 -and $delta -lt 4) "$($run.Label) private memory change $delta MiB without sustained growth"
        Assert (Test-Path -LiteralPath (Join-Path $run.Directory 'pet_save.txt.bak')) "$($run.Label) wrote a real five-minute autosave before exit"
        if (!$run.Process.CloseMainWindow() -or !$run.Process.WaitForExit(4000)) { throw "$($run.Label) did not close cleanly" }
        $log = $run.Output.GetAwaiter().GetResult()
        Set-Content -LiteralPath (Join-Path $Checkpoint "resource-$($run.Label)-app.log") -Value $log
        Assert ($run.Process.ExitCode -eq 0 -and $log.Contains('Saved: autosave.')) "$($run.Label) reports its timer write and a clean exit"
        if ($run.Label -eq 'idle') {
            Assert ($log.Contains('Reaction: Hi there!') -or $log.Contains('Reaction: I missed you!')) 'Idle scenario processed gentle particles before measuring'
            Assert ([regex]::Matches($log,'Reaction: A little space').Count -gt 1) 'Idle scenario processed repeated rapid sparks before measuring'
        }
        if ($run.Label -eq 'sleep') { Assert ($log.Contains('Reaction: Zzz...')) 'Sleep scenario was observed asleep' }
        if ($run.Label -eq 'game') { Assert ($log.Contains('Memory: card 0, turns 0.')) 'Game scenario kept an active Memory round with a revealed card' }
    }
} finally {
    foreach ($run in $runs) {
        if (!$run.Process.HasExited) {
            [void]$run.Process.CloseMainWindow()
            if (!$run.Process.WaitForExit(3000)) { $run.Process.Kill() }
        }
        $run.Process.Dispose()
    }
    if ($restoreCursor) { [void][LumiDesktopTest]::SetCursorPos($cursor.X,$cursor.Y) }
    [void][LumiDesktopTest]::SetThreadDpiAwarenessContext($previousDpi)
}
