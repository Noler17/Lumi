# Lumi | Windows handoff

## Current entry point · Windows release

Open [Lumi.exe](Lumi.exe) or follow the [build and controls](README.md). All six stages are implemented. Tests, runnable checkpoints and viva answers are in [Checks](Checks.md). The [block checklist](Process.md#block-checklist) describes each stage's acceptance cases.

The verified setup ZIP and planning checksum still describe the pre-build project. The current C source and verification notes include implementation changes.

## Planning entry point · 17 December 2026

The native setup passed on 17 December. See [test evidence](Checks.md) and the verified setup ZIP one directory up. Use one new build session at High effort. The student waived the model preference. Keep all six stages in that session, including feedback pauses.

Start with [Process](Process.md), [requirements](Desktop-Pet-PRD.md), [architecture](Architecture.md) and [flow](Flow.svg). Inspect Git status and compare the setup source and logs to the verified ZIP. The student requested starting the build after review. Record that direction separately from any personal visual observations. The first implementation block is 1.1. Rebuild the ordinary window as a baseline before editing. No security changes or Linux environment are required by this plan.

The original SHA256SUMS.txt applies only to the original ZIP contents. SHA256SUMS.current.txt describes the planning checkpoint. Check it before starting the build. Later differences are changes to review, never instructions to overwrite work.

## Original handoff · historical context only

Open the existing Windows project “System pet c program project”. Keep the current Git history and local work. Before implementing, inspect the repository and compare any existing files with this package. Verify SHA256SUMS.txt against the extracted files before editing. If an earlier Lumi folder exists, compare and merge selectively.

This cloud session produced design documents only. No Windows builds or runtime tests have been performed here. README.md links to the original conversation. Read Desktop-Pet-PRD.md, Architecture.md, Process.md and Flow.svg. Lumi.png is reference art.

### A1 — reconciled in the current PRD

Update the draft with Lumi the Moonwing Fox, interaction magic, and the improvements below. Treat numeric tuning as provisional. Check that every requirement has an observable test, every action has a result and every optional feature is clearly marked. Record unresolved decisions. Then review the architecture and flowchart against those rules before starting development.

- Separate activity, mood, magic and active screen. Prioritize exit, active screen input, committed care, exhaustion, reactions and finally roaming. Finish eating before automatic sleep. Allow the menu during sleep.
- Weight idle choices by needs. Reuse mirrored poses and layered expressions. Start with raylib shapes. Final look and size remain open. Keep basic effects available and add stronger magic with affection.
- Distinguish dragging from petting, support pause, and test hover, transparent margins, topmost behavior, scaling and usable taskbar boundaries on Windows early.
- Trial normal rates replace the original fast values. Hunger rises 1 per 3 minutes, awake happiness falls 1 per 5 minutes, awake energy falls 1 per 2 minutes, sleep restores 5 per minute and neglect costs 1 affection per 30 minutes. Count gameplay as interaction. Demo mode speeds stat clocks only.
- Prevent repeated rewards at zero hunger. Explain refusals when too tired to play or fully rested. Apply each game result once, including early quit. Keep Ludo optional.
- Use a stable writable save location, a versioned record, five-minute autosaves, exit saving, validation and recovery of the previous good save. No offline decay.
- Check resource use while idle, sleeping and playing. Keep effects bounded. Update the diagram with an explicit frame loop and test retry after save failure.

## Windows verification

Inspect GCC, raylib and architecture compatibility before installing anything. Record exact versions, paths and compile command. Test an ordinary window before transparency and dragging. Run on Windows before claiming Windows behavior passes. Preserve the student's six-stage checkpoints in Process.md.
