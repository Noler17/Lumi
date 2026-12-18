param(
    [ValidateSet(96, 144)][int]$Dpi = 144,
    [string]$ExecutablePath = (Join-Path $PSScriptRoot '../../Lumi.exe'),
    [switch]$GroundOnly,
    [switch]$Demo,
    [switch]$DemoOnly,
    [switch]$WarningOnly,
    [switch]$LiveDpi,
    [switch]$Resources,
    [switch]$ResourcesOnly
)

$ErrorActionPreference = 'Stop'
if (!$DemoOnly -and !$ResourcesOnly -and !$WarningOnly -and !$GroundOnly) {
    $panelLog = Join-Path $PSScriptRoot "release-panels-$Dpi.log"
    & "$PSScriptRoot/verify-release.ps1" -ExpectedDpi $Dpi -ExecutablePath $ExecutablePath *>&1 | Tee-Object -FilePath $panelLog
}
if ($GroundOnly) {
    $groundLog = Join-Path $PSScriptRoot "ground-route-$Dpi.log"
    & "$PSScriptRoot/verify-release.ps1" -ExpectedDpi $Dpi -ExecutablePath $ExecutablePath -GroundRoute *>&1 | Tee-Object -FilePath $groundLog
}
if ($WarningOnly) {
    $warningLog = Join-Path $PSScriptRoot "release-warning-$Dpi.log"
    & "$PSScriptRoot/verify-release.ps1" -ExpectedDpi $Dpi -ExecutablePath $ExecutablePath -WarningOnly *>&1 | Tee-Object -FilePath $warningLog
}
if ($Demo -or $DemoOnly) {
    $demoLog = Join-Path $PSScriptRoot "release-demo-$Dpi.log"
    & "$PSScriptRoot/verify-release.ps1" -ExpectedDpi $Dpi -ExecutablePath $ExecutablePath -Demo *>&1 | Tee-Object -FilePath $demoLog
}
if ($LiveDpi) {
    $target = if ($Dpi -eq 144) { 96 } else { 144 }
    $liveLog = Join-Path $PSScriptRoot "release-live-dpi-$target.log"
    & "$PSScriptRoot/verify-live-dpi.ps1" -TargetDpi $target *>&1 | Tee-Object -FilePath $liveLog
}
if ($Resources -or $ResourcesOnly) {
    $resourceLog = Join-Path $PSScriptRoot 'resource-windows.log'
    & "$PSScriptRoot/verify-resources.ps1" *>&1 | Tee-Object -FilePath $resourceLog
}
