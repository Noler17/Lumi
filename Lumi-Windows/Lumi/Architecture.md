# Lumi | Program architecture

Proposed design for Windows, C and raylib. Read alongside the [requirements](Desktop-Pet-PRD.md) and [build process](Process.md).

![Program flow](Flow.svg)

## One window, one loop

Keep the first version in main.c. Group related functions under comments. The sections below describe responsibilities within that file. Only main opens the window, runs the frame loop and closes the window. Games return control every frame so that Lumi can keep blinking while the player thinks.

| Data | Owner functions | Contents |
|---|---|---|
| App | ChangeScreen, UpdateWindow | Active Screen, previous desktop position, window size, close request, pause flag, drag origin, save reason and pending snapshot |
| Pet | UpdateNeeds, ApplyCare, ChooseMood | Four integer stats, Mood, Activity, position, direction, time since interaction |
| Reaction | ChooseReaction, UpdateEffects | Recent click times, message, Magic enum, expiry time, 32 fixed particle slots |
| Round | StartRound, FinishRound | Selected game and Result, initially IN_PROGRESS |
| Four game structs | Reset, Update and Draw functions for each game | Only the board, choices, counters and timers needed by that game |
| Save file | LoadStats, SaveStats | Version tag then hunger, happiness, energy and affection, in that order |

Use plain structs and enum values. Pass a pointer when a function needs to change a struct. Use a switch on Screen to call each handler. Draw functions read current values. They never adjust scores or needs.

## Startup and frame order

1. Before InitWindow, set transparent, undecorated and topmost flags. If initialization fails, report the error and stop before saving. Start with PET and defaults of 20, 75, 80 and 50. Load only a complete, valid save.
2. Read GetTime and mouse or keyboard input once. Give a system close request priority. Route other clicks using the screen visible at frame start. A menu click cannot also pet Lumi or start a game move.
3. Unless paused or handling a save warning, advance due stat changes using elapsed time under the previous activity. Apply the selected action once. Clamp every stat to 0–100. Determine mood from the updated values. The [PRD](Desktop-Pet-PRD.md) supplies proposed rates and thresholds.
4. Resolve committed care before exhaustion, then reactions before roaming. Let eating finish even at zero energy. Update timers and window bounds. Every five real minutes request an autosave after updates. Apply any screen change before drawing. Use BeginDrawing, clear to BLANK, draw visible layers and call EndDrawing. Repeat. An Exit menu action enters the same save path as a system close.
5. On exit, finish any active unfinished round as QUIT once. Freeze gameplay. Save, then close. If saving fails, continue drawing a warning with Retry and Exit without saving. A retry only repeats the write.

## Screen navigation

| Current screen | Event | Destination or action |
|---|---|---|
| PET | Left release inside without dragging | Show a reaction and remain in PET |
| PET | Right press on body even asleep | MENU |
| MENU | Feed, Play or Sleep | Return to PET with care or refusal message per PRD |
| MENU | Show Stats, Games, Close or Exit | STATS, GAME_SELECT, PET or save path |
| STATS | Back | MENU |
| GAME_SELECT | Choose game | Reset the chosen game and open its screen |
| GAME_SELECT | Back | MENU |
| TIC_TAC_TOE, GUESS, RPS or MEMORY | Round ends | Stay on game screen with result and Replay or Back |
| Any game | Replay after result | Reset only this round |
| Any game | Back | Finish if necessary, then GAME_SELECT |

Use one window with a compact pet view and expanded panels. Save the desktop position once when leaving PET. Pause roaming in all panels. Clamp each new size to the primary work area excluding taskbar and restore the saved position on return. Keep mouse hit tests in window coordinates and movement in desktop coordinates. Stop walking on hover. Latch drag after 5 logical pixels from the press until release. P toggles pause in PET. Discard paused elapsed time, allow inspection, repositioning and exit. Disable care and games while paused. Keep autosave on real time. Use focus traversal and the same handlers for keyboard activation. Transparent pixels may still capture clicks on Windows, so test the actual clickable footprint.

## How movement and magic combine

Keep four separate decisions. Screen determines who receives input. Activity selects the pose. Mood selects the face. Effect adds temporary shapes. A happy walking fox and a hungry walking fox reuse the same leg motion.

| Activity | Enter | Leave |
|---|---|---|
| Idle or sit | Launch or finish action | Weight naps higher at low energy and food requests higher at high hunger |
| Walk | Target chosen | Reach target, hit edge or begin interaction |
| Eat or play | Menu action wakes Lumi | Short action ends, return to idle |
| Sleep | Sleep command, weighted nap below full energy or zero energy in free PET | Full energy or accepted Feed or Play |

Move by speed times elapsed seconds using fractional coordinates. Round only for SetWindowPosition. Mirror local body offsets for left and right. Use the same walk for diagonals. Only start a new automatic activity in PET. Continue stat clocks in panels unless paused. Reset neglect on deliberate input including valid game moves. Demo scales only stat elapsed time. Use real time for the click cooldown. Sleep recovery can finish in any view.

For left clicks, check sleep, rapid clicks, hunger, exhaustion, low affection or happiness, high affection, then the ordinary response. Use the first match. Keep four recent pet click times to detect four completed clicks within three seconds. A gentle awake click can give one affection point at most every ten seconds. Give a new reaction a short expiry time. Keep the shield tied to sleep. Clear temporary overlays on screen changes. Layer hearts, zigzags, leaves, stars and victory bursts per PRD. Increase sparkle density at affection 75 within the pool. Use static cues for reduced motion.

**Example** — At hunger 80, a click produces “Snack time?” Choosing Feed reduces hunger to 55 and adds two affection points. Lumi stops walking, eats and emits green leaves. When the animation ends, Lumi returns to idle. The next click checks the current needs again.

## Games and shared outcomes

| Game | Fixed data | Decision order |
|---|---|---|
| Tic-Tac-Toe | Nine cells, turn | Reject occupied cells. Check win and full board after each move before allowing another move. Pet chooses an empty cell. |
| Guess the Number | Secret, input buffer, attempts | Validate 1–100, count valid guesses, check correct answer before seventh-attempt loss, then show direction and distance hint. |
| Rock-Paper-Scissors | Two move enums | Accept one choice, sample the pet move once, compare and reveal both. |
| Memory Match | 16 symbols, 16 matched flags, two indices, turns, reveal deadline | Ignore duplicate or matched picks. Lock card picks during mismatch reveal, keep Back and exit active. Check eight pairs before the 20-turn loss. |

FinishRound accepts a result only while IN_PROGRESS. Store the result first, then apply happiness once. Win gives +10, loss −3, quit −2 and draw 0. Replay resets game data without clearing pet stats. Ludo is an optional later screen using the same result rules.

## File boundary

Validate LUMI version 1 and exactly four bounded integers under %LOCALAPPDATA%\Lumi. Try pet_save.txt, then its .bak, then defaults. Report damage. Write a sibling temporary file, check write and close, then validate it. Rotate only a valid primary to backup before promoting the temporary file. Check every rename and preserve a valid recovery copy on failure. Restore no elapsed time, clicks or rounds.

SAVE_ERROR owns input and freezes updates. Retry writes the captured stats only. Successful autosave or Continue unsaved resumes the previous screen with a fresh time baseline. Successful exit save or Exit without saving closes. A close during an autosave warning switches once to the exit path and captures post-quit stats. Repeated close during an exit warning leaves the warning visible.

## Boundary cases for implementation

### Window and input

Use one coordinate system for the primary work rectangle, window origin and cursor. Measure a known movement first. The installed raylib header exposes monitor dimensions but no work-area query. Never equate full monitor height with usable height. Trial a raylib-only calibration using a normal maximized probe before the transparent window, measuring client origin and dimensions with the same DPI flags. Verify against the visible desktop at each tested scale. If this fails, offer user-adjustable insets with a visible preview and test all edges before roaming. Do not silently use a guessed taskbar height or add native APIs. If neither works, report the exact failed condition.

For each axis constrain origin between work start and work end minus window extent. If the panel is larger, reflow controls to fit first. Recheck after display changes and panel transitions. Save the paw anchor once on leaving PET. A nested panel must not overwrite it. Keep the window compact and flip bubbles inward at edges. Never enable whole-window mouse passthrough while the body needs clicks. Record whether margins intercept the application behind Lumi. Shrink unused margins if intercepted and report any remaining limitation.

Track the desktop cursor from the current window position plus local pointer. Hold movement on press. Compare squared displacement from the original press to 25 in logical units. Once crossed, keep the original grab offset and never pet on release. Cancel pending gestures on focus loss, panel change or lost release. Releasing outside the body without a drag cancels the click. Stop dragging on release even at an edge. Disable raylib's automatic Esc exit when adding screen-specific Back handling. Route a single action per frame, with system close first. Ignore held keys across transitions until released.

### Clock and action ownership

Use separate elapsed remainders for hunger, awake happiness, awake energy, sleep recovery and neglect. Keep active-play seconds for reactions and animation, and real running time for autosaves. Pause freezes activity in place and clears pending clicks. Resume without replaying elapsed pause or save-warning time. Detect a long gap after system suspend and reset the time baseline. Test a simulated overnight gap separately from ordinary low frame rates. Do not stop clocks merely because another application has focus.

Apply due ticks under the preceding activity before resolving a care request. Commit each accepted action once. If a threshold and a click coincide, use the post-tick values. Refusals never award stats. Eating or play completes even under a panel unless paused. Clear rapid-click history on sleep. Only completed awake pet gestures enter it. A sleeping click shows Zzz without a reward. On wake, discard leftover sleep recovery. Preserve unrelated clock remainders.

Enter or leave demo only in free PET without a committed action or drag. Keep a copy of the normal pet state with relative timers. Demo never writes trial values into a real save. On leaving restore the normal state, clear transient input and reset the frame baseline. On exit from a demo game finish the trial round once and save only the normal copy.

### Round and save safety

Only StartRound creates an active round. Selecting Games, viewing a result or opening a save warning must never create one. Record the outcome before applying its delta. The last legal move can win before the draw or loss check. Reject oversized Guess input without truncating it into a valid number. Memory locks card choices during a mismatch but Back still quits exactly once.

Resolve the save directory from LOCALAPPDATA and check path length, directory creation and file errors. Never fall back to the working directory. Reject extra data after the single record. Preserve unreadable or newer-version data. On a newer version offer read-only play with a clear warning and explicit exit without saving. Never promote a stale temporary file on startup. Test interrupted rotation with only a valid backup left. On Windows handle an existing destination explicitly, never delete the only valid copy. Use a disposable test directory for all destructive fixtures. Check for another writer before replacing a changed record and report a conflict instead of silently overwriting it.
