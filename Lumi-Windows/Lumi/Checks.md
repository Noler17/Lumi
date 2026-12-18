## A1 review
Original ZIP retained. Before editing, 9/9 SHA-256 entries matched. No earlier tracked project or Git commits found.

Reviewed all 12 requirement rows, trial rates, care boundaries, game scoring and retry paths. Checked links, six stages and SVG structure. Inspected the PNG export. Traced a failed exit save back to write without revisiting FinishRound. These are design checks. Runtime behavior remains to be tested at each stage.

## Windows setup
Windows NT 10.0.26300 x64. Initial PATH and C drive search found no GCC or raylib.

Portable w64devkit 2.12.1 with GCC 16.2.0 (x86_64-w64-mingw32) and raylib 6.2 (pe-x86-64). Both archives matched GitHub SHA-256 digests. No PATH edits. Registry AppliedDPI 144 suggests 150% scaling. Actual window scale remains unverified.

From the folder containing main.c run in PowerShell on an approved development machine with these paths.

```powershell
$tools="C:\Users\NOOHH\AppData\Local\LumiTools"
$ray="$tools\raylib-6.2_win64_mingw-w64"
& "$tools\w64devkit\bin\gcc.exe" -std=c11 -Wall -Wextra -Werror main.c -I "$ray\include" -L "$ray\lib" -o LumiSetup.exe -lraylib -lopengl32 -lgdi32 -lwinmm
if ($LASTEXITCODE) { throw "Compile failed" }
.\LumiSetup.exe
```

Build passed with warnings treated as errors. Launch blocked before initialization by Windows Code Integrity events 3077 and 3033 (enterprise signing requirement). No frame, display measurement or exit test passed. Keep Stage 1 pending until policy-approved execution and student feedback.

Expected test sequence

1. Open an ordinary 640 × 360 window with a mint crescent and readable Esc hint. Check reported display size and scale.
2. Press Esc. Check for positive frame count and exit code 0. Repeat with the title-bar close button.
3. Record the observed results before changing any window flags.

## Setup walkthrough and viva

InitWindow opens the drawing surface. Each loop clears the last picture, draws two overlapping circles and text, then presents the frame. CloseWindow releases resources.

- Why two circles? The second matches the background and covers part of the first to form a crescent.
- Why limit FPS? It avoids redrawing as fast as the CPU allows.
- Why test a plain window first? It isolates graphics initialization from transparency and desktop positioning.

## Setup retest · 16 December 2026, 22:56 local time

The strict build above with output LumiSetup-check.exe passed and objdump confirmed x86-64. The original unsigned LumiSetup.exe matched SHA-256 09CD3AF1B25786090F1E96AD98C56954FEEEB427D0DBE5822944714E9327AA05. A normal launch of that original file failed before startup. Smart App Control was On. New Code Integrity events 3077 and 3033 named LumiSetup.exe and policy 0283AC0F-FFF1-49AE-ADA1-8A933130CAD6 (VerifiedAndReputableDesktop). No security settings changed.

Stage 1 remains blocked. On a Windows development PC authorized for local builds, extract the source package. Use the matching x64 tools listed above and adjust $tools to their parent folder. Run the build commands above. After closing with Esc, run $LASTEXITCODE immediately in PowerShell. Then launch .\LumiSetup.exe again, click X and check $LASTEXITCODE again. Record the display, scale, appearance, both frame counts and both exit codes. Both counts must be positive and both exit codes zero. Student feedback is required before Stage 1.

Microsoft guidance is available in the [Smart App Control FAQ](https://support.microsoft.com/en-us/windows/security/threat-malware-protection/smart-app-control-frequently-asked-questions).

## Personal laptop retest · 16 December 2026, 22:59 local time

Windows Home, Smart App Control On. Rebuilt main.c with the strict flags above into LumiSetup-check.exe and verified x86-64. Retried the unchanged original executable after matching its hash. Launch failed with new events 3077 and 3033 at 22:59:48. Rendering, scale, Esc, X and clean exit remain unverified. WSL is absent. A Linux preview would be supplementary only. Stage 1 remains on hold.

## 17 December 2026 · Native Windows setup passed, student feedback pending

Smart App Control reported Off before launch. Rebuilt LumiSetup.exe using the command above. Both runs showed the mint crescent, Lumi title and readable Esc prompt in a normal window. Both logs reported 640 × 360, display 2560 × 1600 and raylib window scale 1.00 × 1.00. This window scale differs from the earlier Windows DPI estimate. Verify actual pointer and window coordinates at multiple scaling settings during Stage 1.

| Action | Log | Frames | Exit code |
|---|---|---:|---:|
| Esc | test-escape.log | 1667 | 0 |
| Title-bar X | test-close.log | 907 | 0 |

Both windows closed cleanly. No Stage 1 changes. Wait for student feedback.

## 17 December 2026 · Planning review

All 12 requirement IDs appear in the process. The six stages contain 16 ordered blocks. Local document links resolved and Flow.svg parsed with its retry path. The setup source, executable and two successful logs matched Lumi-Setup-Verified.zip byte for byte. The student requested beginning the build after this review. No separate student visual test result was reported. Block 1.1 is next. Work-area calibration and all new behavior still need runtime verification.

## Block 1.1 · Actual Windows desktop

Before editing, 14 planning-manifest entries and four verified setup ZIP entries matched. GCC 16.2.0 with raylib 6.2 passed the strict x64 rebuild. The rebuilt ordinary window showed the original mint and purple pixels. Esc closed after 68 frames and the native title-bar button closed after 63 frames, both with exit code 0. The harness placed the visible test window on a controlled backdrop before sampling. Earlier harness attempts had unreliable placement and close-button targeting.

The 128 × 128 overlay kept the previous application's keyboard focus on both launches. Its client area matched its frameless Windows bounds. On a focused light backdrop the margin and cutout both measured FFF1F4FD. On a focused dark backdrop they both measured FF21253A. The crescent measured FF9AF5DA in both captures. Windows reported a topmost window. Once focused, Esc and Alt+F4 exited with code 0 after 91 and 64 frames respectively. This block used the baseline raylib 1.00 coordinate scale. Compare actual Windows scaling in Block 1.2.

[Runnable checkpoint](checkpoints/1.1/Lumi-1.1.zip) · [Baseline log](checkpoints/1.1/baseline-windows-verification.log) · [Overlay log](checkpoints/1.1/overlay-windows-verification.log)

## Independent Block 2.1 logic · Simulated elapsed time

The clock harness passed at 30 and 60 simulated FPS. It covered the 30-minute awake example, deliberate interaction, four minutes asleep, pause, an eight-hour suspend gap, demo at 60×, snapshot restore and value limits. The 60 FPS test initially found a missed tick caused by floating-point rounding over 30 minutes. Both rates passed after increasing the clock tolerance to one tenth of a microsecond. Windows UI integration remains pending.

[Simulation log](checkpoints/2.1/needs-simulation.log)

## Block 1.2 · Actual Windows work area and gestures

The hidden raylib window measured a 2560 × 1552 usable area at 96 DPI and a 2560 × 1528 usable area at 144 DPI. Both matched the native primary work rectangle. Measured window sizes were 128 × 128 and 192 × 192 respectively. Both tests preserved launch focus, showed the backdrop through the margin and cutout, reached all four corners, kept the taskbar clear and exited cleanly with Esc.

Four logical pixels remained a click at both scales. At 100%, exactly five pixels began the drag. At 150%, eight physical pixels were the first whole physical pixel at or above the threshold, equal to 5.33 logical pixels. Returning to the press position, releasing outside and losing focus awarded no extra click. The transparent margin intercepted the click from the backdrop at both scales. Lumi recognized no pet action from it. Windows scale was restored to the original 150%.

The maximized-probe trial left a maximized flag on the next raylib window. The working solution keeps one window hidden during measurement and uses raylib's placement behavior for centered and oversized windows to recover the usable rectangle. The first-show focus setting and physical framebuffer dimensions were also verified after fixes.

[Runnable checkpoint](checkpoints/1.2/Lumi-1.2.zip) · [100% log](checkpoints/1.2/input-100-percent.log) · [150% log](checkpoints/1.2/input-150-percent.log)

## Block 1.3 · Actual Windows appearance

Captured idle, blink, left walk, right walk and sleep at 150%. The mint wing, tall ears and crescent were visible. The idle samples preserved both paw positions across a blink, the walk images showed mirrored features, and the sleep image showed lowered features and closed eyes. Escape closed the drawing checkpoint cleanly.

[Runnable checkpoint](checkpoints/1.3/Lumi-1.3.zip) · [Drawing log](checkpoints/1.3/drawing-windows-verification.log) · [Light idle](checkpoints/1.3/idle-light.png) · [Dark sleep](checkpoints/1.3/sleep-dark.png)

## Stage 1 · Desktop and movement

The actual Windows window traveled, blinked while stationary under the pointer, rested after a walk, and turned at an edge. R held the window in place even after the pointer moved away. Dragging while R was active still reached the expected corner. Window bounds stayed within the real work area, and Esc exited cleanly after 520 frames.

[Runnable Stage 1 checkpoint](checkpoints/1.4/Lumi-Stage-1.zip) · [Movement log](checkpoints/1.4/movement-windows-verification.log)

Extract the Stage 1 checkpoint. From the extracted directory run:

```powershell
$tools = 'C:/Users/NOOHH/AppData/Local/LumiTools'
$ray = "$tools/raylib-6.2_win64_mingw-w64"
& "$tools/w64devkit/bin/gcc.exe" -std=c11 -Wall -Wextra -Werror main.c -I "$ray/include" -L "$ray/lib" -o Lumi-Stage-1.exe -lraylib -lopengl32 -lgdi32 -lwinmm
if ($LASTEXITCODE) { throw 'Compile failed' }
.\Lumi-Stage-1.exe
```

Watch Lumi travel, hover over the head, then click the fox so it can receive the R and Esc keys. Drag from the head or torso. R stops automatic motion. Esc and Alt+F4 close the focused pet.

- **How is the background transparent?** The window requests an alpha channel. Every frame begins with transparent pixels, and the drawing functions paint only the shapes they need.
- **Why distinguish logical and physical pixels?** The pet uses the same drawing coordinates at different scales. Windows moves and bounds the window in physical pixels, so a larger displayed pet needs more desktop pixels of clearance.
- **How do you tell a click from a drag?** Compare displacement from the original press with five logical pixels. Once crossed, it remains a drag until release.
- **How does walking stay consistent at different frame rates?** The window moves by speed times elapsed seconds. Fractional positions carry over so rounding happens only when moving the Windows window.

## Stage 2 · Needs, moods and reactions

On the 150% Windows desktop, D advanced hunger in demo mode, P kept all four displayed log values fixed over another demo tick, and turning D off restored 20 / 75 / 80 / 50. The simulated 30 and 60 FPS clocks independently matched the long-duration reference values. Real Windows pet actions at the top-left corner showed gentle speech and a static heart, followed by a zigzag on the fourth action within three seconds. Only one affection point was awarded. Speech cleared and Alt+F4 exited cleanly.

[Runnable Stage 2 checkpoint](checkpoints/2.2/Lumi-Stage-2.zip) · [Clock controls](checkpoints/2.1/clock-controls-windows.log) · [Reaction controls](checkpoints/2.2/reaction-controls-windows.log)

Extract the checkpoint and use the Stage 1 compile command with both source files. Replace the source and output part with `main.c pet.c` and `-o Lumi-Stage-2.exe`. Click Lumi to focus it. Use Space to pet, P to pause, D to toggle demo and R to reduce movement. A rapid sequence should trigger the different face and spark.

- **Why use elapsed time for needs?** A fast and a slow computer can draw different numbers of frames in the same three minutes. Both still need to advance hunger by one point.
- **What makes a click rapid?** Keep the last four completed pet actions and compare the newest time with the oldest. Exactly three seconds counts.
- **What does demo mode speed up?** Only the need clocks. The timing of speech, walking and the click window continues at the normal rate.

## Block 3.1 · Actual Windows menu and Stats

At 150% and 100%, Menu and Stats accepted keyboard and mouse input, skipped unavailable actions, showed visible focus, ignored a pending click after focus loss, fit all four corners and restored the exact pet origin after nested Back. The 100% run used a temporary executable initialized asleep. The logged sleeping response confirmed the starting state before the menu action. The checkpoint executable uses the normal starting state. Both runs closed cleanly with Alt+F4, and Windows scale was restored to 150%.

[Runnable checkpoint](checkpoints/3.1/Lumi-3.1.zip) · [100% log](checkpoints/3.1/menu-100-percent.log) · [150% log](checkpoints/3.1/menu-150-percent.log)

## Stage 3 · Care and magic

The real Windows menu applied one Feed and one Play, showed their static effects, and allowed viewing Stats while feeding. The ordinary run moved from 20 / 75 / 80 / 50 to 0 / 75 / 80 / 52 after Feed and 0 / 90 / 70 / 55 after Play. Repeat Feed and Sleep showed the expected refusals. The sleeping fox displayed a shield and could exit from Menu. A disposable Windows build initialized with 1 hunger, 0 energy and 75 affection showed extra leaves and finished chewing before showing its sleep shield. Isolated model tests also covered the 80-to-55 Feed, Play's 20/21 boundary and sleep recovery.

[Runnable Stage 3 checkpoint](checkpoints/3.2/Lumi-Stage-3.zip) · [Care controls](checkpoints/3.2/care-controls-windows.log) · [Exhaustion fixture](checkpoints/3.2/care-exhaustion-windows.log)

Extract the checkpoint. Use the Stage 1 compiler paths with `main.c pet.c` and `-o Lumi-Stage-3.exe`. Right-click Lumi or press M while focused. Use Tab, Shift+Tab and Enter for actions and Esc to Back out. Show Stats displays the actual before-and-after values.

- **Why does care have a timer?** A menu action changes the stats once, then the timer lets the animation finish before another action can compete with it.
- **How does Lumi handle zero energy while eating?** The accepted bite starts chewing. The free pet checks for automatic sleep after the care timer finishes.
- **What prevents the same mouse press from using two screens?** Each frame handles the screen that was active at its start. A panel button only activates after a matching press and release.

## Stage 4 · Game selection and Tic-Tac-Toe

In the real Windows selector, Back kept happiness unchanged. Esc and Alt+F4 each deducted two points from a separate unfinished round. In Tic-Tac-Toe, keyboard and mouse input completed a loss followed by a win after Replay. Occupied-cell input produced no move. Both players used distinct empty squares, and the two results changed happiness from 75 to 72 and then 82. Back from the finished win caused no extra penalty. The model tests separately verified all eight winning lines, the last-cell win and a full-board draw.

[Runnable Stage 4 checkpoint](checkpoints/4.2/Lumi-Stage-4.zip) · [Selector log](checkpoints/4.1/selector-windows.log) · [Board log](checkpoints/4.2/tic-windows.log)

Extract the checkpoint and compile as in Stage 3 with the output name `Lumi-Stage-4.exe`. Open Games and choose Tic-Tac-Toe. Use arrows and Enter or the mouse to choose a cell. Replay restarts the board. Back leaves the round.

- **How does the code find a winner?** It checks eight groups of three cells after each legal move, then checks whether the board is full.
- **How does Lumi pick a square?** Count the empty cells, choose a random number in that range, and find the empty cell with that rank.
- **Why does the result score only once?** The scorer accepts an outcome only while the round is active. It stores the result before changing happiness.

## Stage 5 · Four playable games

The Windows UI run used a disposable Guess secret of 50 and a known order for the Memory cards. Guess rejected invalid input and won on valid attempt seven. A held Rock choice resolved once, then Replay allowed a fresh choice. Memory ignored both a repeated click and an extra click during a reveal. Esc quit during the reveal, and the next round completed all eight pairs by keyboard. The normal checkpoint executable uses random choices and shuffled cards. The separate game model harness covered all nine hand combinations and both Memory outcomes on turn 20.

[Runnable Stage 5 checkpoint](checkpoints/5/Lumi-Stage-5.zip) · [Windows game controls](checkpoints/5/games-ui-windows.log) · [Game models](checkpoints/game-models/games-simulation.log)

Extract and compile as in Stage 3 with `-o Lumi-Stage-5.exe`. Select a game from Games. Use digits and Backspace in Guess, or arrows and Enter on a board. Tab reaches Back or Replay. While Memory shows a mismatch, Back remains available.

- **Why check for a correct guess first?** A correct seventh guess wins. Only an incorrect seventh guess ends the round in a loss.
- **How does Memory count turns?** It counts one turn after two different hidden cards are selected. The timer prevents further picks while those cards are visible.
- **Why can a held Rock key not reroll?** Input activates on a new press and the shared round closes as soon as the choice produces a result.

## Blocks 6.1 and 6.2 · Windows persistence and recovery

The app started normally with no save folder, wrote the exact care result, reopened a day-dated save from a different working directory, and saved the normal snapshot after exiting demo. A truncated primary loaded from backup. A newer-format primary stayed byte-for-byte untouched after explicit exit without saving. Model and file fixtures also exercised missing, overflowing, out-of-range, extra and interrupted records, as well as a changed primary written by another writer.

A real Windows sharing lock denied writes on exit and two further retries. The original record stayed intact. After releasing the lock, one retry wrote happiness 58 from 60 during an unfinished round, retained the 60 record in the backup, and a restart loaded 58. A test build with an advanced starting save clock crossed the 299-to-300-second threshold on Windows. It exercised Continue unsaved and closing during an autosave warning. The timing fixture changed only the initial save-clock reading.

[Windows persistence and warning log](checkpoints/6/save-controls-windows.log) · [Isolated file cases](checkpoints/6.1/save-windows-files.log)

## Stage 6 · Release demonstration and desktop verification

The clean release build used GCC 16.2.0, raylib 6.2 and strict C11 warnings. The release links as a Windows GUI application, so a normal launch opens the pet without a separate console. In the earlier Windows demonstration, Lumi walked, responded to hunger 80, ate, and showed hunger 55 in Stats. Rock-Paper-Scissors produced a win and raised happiness from 60 to 70. Menu Exit saved 55 / 70 / 100 / 53. Restart loaded those exact four values.

At true Windows 100% and 150% scale, Menu, Stats, game selection and the four game panels fit at all four work-area corners. Back restored the exact pet position and the bottom-right save warning fit before a successful retry. The 150% run initially treated the selector's return visits as extra openings. Recounting the raw log confirmed the expected 20 selector visits, four entry visits plus sixteen returns. A live process recalibrated correctly in both scale directions. Windows was restored to the original 150%.

The final Windows GUI executable repeated the full demonstration at 150%. Feeding changed hunger from 80 to 55, Rock-Paper-Scissors ended in a draw, and Menu Exit saved 55 / 60 / 100 / 53. Restart loaded those exact values. The final build also passed launch focus, 150% panel geometry, drag in reduced motion, the bottom-right save warning and Retry, and the resource checks below. The 100% panel sweep used the same C source before the final Windows GUI link, with the console hidden by the test launcher. An additional sweep on the packaged executable at 100% is pending.

[Runnable release](Lumi.exe) · [Build and controls](README.md) · [Final GUI demo](checkpoints/6/release-demo-144.log) · [Demo application log](checkpoints/6/release-demo-app.log) · [Demo restart log](checkpoints/6/release-demo-restart.log) · [Earlier win demonstration](checkpoints/6/release-demo-console-app.log) · [100% panels](checkpoints/6/release-panels-96.log) · [150% panel evidence](checkpoints/6/release-panels-144-recount.log) · [GUI save warning](checkpoints/6/release-warning-144.log) · [Live 100%](checkpoints/6/release-live-dpi-96.log) · [Live 150%](checkpoints/6/release-live-dpi-144.log)

[Hunger cue](checkpoints/6/demo-hungry.png) · [Stats after Feed](checkpoints/6/demo-fed-stats.png) · [Game result](checkpoints/6/demo-game-result.png)

- **Why write a temporary file first?** Lumi can validate the entire replacement before moving the old primary. The backup provides a recovery point if replacement stops partway through.
- **Why does Retry keep the same stats?** The application captures one save snapshot and keeps simulation frozen on the warning screen. Retry only repeats the file write.
- **How does Lumi avoid double-scoring on a failed exit?** The exit request records the quit result before capturing the snapshot. Later Retry presses use that snapshot without ending the round again.
- **How does demo protect normal progress?** It copies the normal needs when demo starts. Autosave and exit save that normal copy while the demonstration is active.

The release targets one primary monitor. Transparent margin clicks can reach Lumi's window and intercept the application underneath. The work area is recalculated on detected scale or resolution changes. Restart after a taskbar-only layout change to measure the new bounds.

### Five-minute Windows resource run

Three visible instances of the final Windows GUI executable ran in parallel. The idle instance used reduced motion to hold its idle pose. The sleep instance started with zero energy and showed its sleeping reaction. The game instance had a Memory Match card revealed in an active round. The test sampled Windows process CPU time, working set and private bytes at the start of measurement and once per minute.

| Scenario | Peak one-minute CPU, one logical core | Private memory at start → minute five |
|---|---:|---:|
| Idle | 9.50% | 60.84 → 61.04 MiB |
| Asleep | 9.36% | 91.48 → 59.89 MiB |
| Active game | 9.77% | 113.70 → 65.11 MiB |

None of the three showed sustained memory growth. The idle setup exercised repeated gentle and rapid effects. Each instance wrote a real five-minute autosave and closed cleanly after sampling.

[Minute-by-minute Windows measurements](checkpoints/6/resource-samples.csv) · [Resource and autosave log](checkpoints/6/resource-windows.log)

### Bottom-edge walking update

The updated Windows GUI executable started with its window bottom aligned to the taskbar boundary at 150% scale. Lumi walked horizontally, rested, and returned to the bottom after the test repositioned the window higher up. A separate motion harness exercised both side turns, descent, pause, reduced motion, and drag gating at simulated 100% and 150% scale. The live Windows run also verified a clean exit and save. The full demonstration and five-minute measurements above describe the earlier release.

[Live Windows movement check](checkpoints/6/ground-route-144.log) · [Motion harness results](checkpoints/6/ground-motion-model.log)

### Terminal output for the viva

Both Windows launchers built with strict warnings. The console launcher and the desktop launcher each opened a visible fox window and printed the starting needs while their output was being captured, before the test closed the window. Both then logged a successful save to an isolated test directory and exited with code zero. Both launchers use the same C source.

[Windows terminal output check](checkpoints/6/terminal-build-windows.log)

## Independent logic and file checks

- Block 2.2 thresholds, inclusive rapid-click window, cooldown and idle weighting passed with fixed values. [Reaction simulation](checkpoints/2.2/reactions-simulation.log)
- Block 3.2 care and refusal boundaries passed with fixed stats. [Care simulation](checkpoints/3.2/care-simulation.log)
- Block 4.1 scoring passed, including selector, all outcomes and repeated finish. [Scoring simulation](checkpoints/4.1/scoring-simulation.log)
- Blocks 4.2 and 5.1–5.3 passed fixed choices for game rules and reachable shared outcomes. The Windows integration checks above cover keyboard input, replay, and panel bounds. [Game simulations](checkpoints/game-models/games-simulation.log)
- Block 6.1 file logic passed actual Windows checks in a temporary directory. Two attempts failed while the slot was locked, and the next write succeeded after it was released. The Windows integration checks above cover save age, separate working directories, the exit warning, and autosave. [File test log](checkpoints/6.1/save-windows-files.log)
