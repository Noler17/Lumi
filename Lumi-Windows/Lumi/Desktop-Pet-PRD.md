# Lumi the Moonwing Fox
## Product Requirements Document

**Version 1.2 · Reviewed implementation plan · Windows · C and raylib**

## 1. Purpose

Build Lumi, a small fox with tall ears, mint wings and a crescent, as a desktop companion that walks around the screen, reacts to care, plays games and remembers its owner between sessions. The project should be simple enough for a beginner-to-intermediate C student to explain and modify during a college viva.

The primary user is a student who wants occasional interaction while working on a Windows desktop. A second audience is the examiner who needs to see how the program uses C structures, decisions, loops, graphics and file handling.

**Success means** the student can compile the application, demonstrate all six stages, close it through the menu and reopen it with the same saved stats. The four core games are required. Ludo is optional.

## 2. User experience

On launch, the pet appears directly over the desktop. It walks for a while, pauses, blinks and sometimes settles down to sleep. A short left-click on the awake fox produces a short reaction. A right-click opens a menu beside the pet. The owner can check its needs, feed it, play with it, let it sleep or start a game.

For example, a hungry pet might say “Snack time?” After feeding it, the owner can open Show Stats to see hunger decrease. If the pet is otherwise comfortable, its next reaction should reflect that change.

### Navigation

- **Pet** → left-click → temporary speech bubble → Pet
- **Pet** → right-click → Menu
- **Menu** → Feed, Play or Sleep → Pet
- **Menu** → Show Stats → Back → Menu
- **Menu** → Games → select a game → result or quit → Games
- **Games** → Back → Menu → Close → Pet
- **Menu** → Exit → save stats → close application

## 3. Functional requirements

| ID | Requirement | How to verify |
|---|---|---|
| FR-01 | Display a small transparent, borderless, always-on-top window. Draw the pet with raylib shapes. | Place another ordinary window behind the pet. Its contents remain visible around the pet, with no title bar or solid background. |
| FR-02 | Move the actual window randomly using SetWindowPosition. Alternate walking with rest and sleep. Include blinking or bouncing. | Observe movement and pauses. Check that the pet stays visible at each screen edge. |
| FR-03 | Track hunger, happiness, energy and affection over time. | Observe changes in Show Stats and check that repeated actions keep all values in range. |
| FR-04 | Use current needs and interaction history to select left-click reactions. Display short text in a bubble. | Compare reactions when comfortable, hungry, tired, neglected and clicked repeatedly. Verify the bubble disappears. |
| FR-05 | Right-clicking the pet opens a custom menu with Feed, Play, Sleep, Show Stats, Games and Exit. | Verify all six options are readable, clickable and trigger once per click. |
| FR-06 | Provide four playable games with instructions, feedback, an end condition and a way to leave. | Complete each game and quit a separate round. Verify navigation and stat changes. |
| FR-07 | Save all four stats on normal exit and load them on startup. | Compare values immediately before exit and after restart. First launch must work without a save file. |
| FR-08 | Separate activity, mood, magic and screen. Mirror one walk and layer faces and effects. | Compare happy and hungry walks in both directions. Check stationary paws during blinks and readable wings and crescent on light and dark windows. |
| FR-09 | Drag from the body after 5 logical pixels of travel. Otherwise pet on release inside. | Try 4 and 5 pixels, return after crossing, release outside and press in transparent space. Only the first inside click gives affection or enters click history. |
| FR-10 | P toggles pause in PET. Freeze simulation, effects and gameplay clocks. Allow resume, drag, inspection and exit. | Pause across a tick, inspect stats and resume. No catch-up or care or game reward while paused. Show disabled controls and pause status. |
| FR-11 | Keep the window inside the primary work area. | At 100% and 150% scaling try all corners, hover, drag, open each panel and return. Check taskbar clearance, restored position, largest spell and readable controls. Test clicks through margins against another app and record any interception. |
| FR-12 | Bound resource use. | Compare CPU and memory in Task Manager over five minutes each idle, asleep and playing. Repeat spell bursts. Reject sustained growth, a busy loop or more than 32 simultaneous particles. |

### Interaction details

Pause walking while the pointer is over the pet or a menu, stats panel or game is open. Keep the pet window small during normal use. Expand and reposition it when needed so controls stay on screen. Restore the pet view when the owner returns. Support one primary monitor for the first release.

## 4. Pet behavior

The following values are **proposed defaults for testing**. They can be adjusted after the student tries each stage. All stats use whole numbers from 0 to 100. Higher hunger means the pet needs more food.

| Stat | Initial value | Change during use |
|---|---:|---|
| Hunger | 20 | Increases by 1 every 3 minutes, including during sleep |
| Happiness | 75 | Decreases by 1 every 5 awake minutes |
| Energy | 80 | Decreases by 1 every 2 awake minutes and recovers by 5 per sleeping minute |
| Affection | 50 | Decreases by 1 after each 30 minutes without interaction |

Use elapsed time so slower computers produce the same changes. Limit every result to 0–100. Carry fractional intervals across frames. Reset neglect on deliberate interaction including valid gameplay. In a controlled clock test with random naps suppressed at 30 and 60 FPS, 30 unattended awake minutes from defaults give 30/69/65/49. A game move at minute 29 keeps affection at 50. Four minutes asleep from defaults give 21/75/100/50. Demo mode (trial 60×) changes stat clocks only. Repeat the awake test in 30 seconds and compare movement, speech, click windows, game delays and autosave with normal speed.

| Action | Proposed effect |
|---|---|
| Feed | At positive hunger subtract 25 and add 2 affection once. At zero say “Already full” and change nothing |
| Play | Above 20 energy add 15 happiness and 3 affection, spend 10 energy. Otherwise say “Too tired” without changes |
| Sleep | If already sleeping say “Already asleep” without resetting recovery. At 100 say “Fully rested”. Otherwise stop walking and recover energy. Wake at full energy or when the owner successfully starts Feed or Play. |
| Show Stats | Display all four names and values, with a clear indication that high hunger means the pet needs food |
| Win a game | Increase happiness by 10 |
| Lose a game | Reduce happiness by 3 |
| Quit an unfinished round | Reduce happiness by 2 |
| Draw or leave game selection | No change |

Apply each game outcome once. Returning from a finished round must never count as quitting it.

### Action checks and priority

Exit first, then input for the active screen, committed care, exhaustion, reactions and roaming. Consume each input once. Allow the menu while asleep. During eating or play finish the animation before automatic sleep and disable competing care. Check Feed at 1 hunger and 0 energy, then repeat at zero. Expect one reward, chewing before sleep and no reward for the repeat. Try Play at 20 and 21 energy and Sleep at 99 and 100. Refusals preserve activity and display the reason. Defer automatic sleep in panels until PET resumes.

Weight idle choices by need. With the same sequence of random samples compare energy 15 and 80. Expect more naps at 15. Compare hunger 80 and 20 at equal energy. Expect more food requests at 80. Zero energy forces sleep in free PET.

At affection 50 verify hearts on gentle petting, a zigzag on rapid clicks, leaves on feeding, a star chase on play, a shield during sleep and one burst on victory. Repeat at 75 with brighter or additional sparkles within the same limit. Clear transient magic on screen changes. Verify the shield disappears on waking. Extra flight and victory poses are optional.

### Controls and accessibility

While focused in PET use M for Menu, Space for a gentle pet, P for pause, R for reduced motion and D for demo. Show the active modes and list shortcuts in Menu. Reduced motion stops autonomous travel, bobbing and particle movement. Preserve drag and static feedback. Demo starts off, scales stat time only and never overwrites normal progress. Capture normal stats and timer remainders on entry, restore them on leaving and save only the normal snapshot while demonstrating. Test exit and restart from demo. Treat these controls as initial bindings for usability testing.

Tab and Shift+Tab cycle enabled items with a visible focus marker. Enter activates one item. Use arrows and Enter for game grids, digits, Backspace and Enter for Guess. Esc exits in PET and otherwise performs Back or Menu Close. Use Alt+F4 for a system close everywhere. In SAVE_ERROR require explicit Retry or Skip, with Retry focused first. Test every screen without a mouse.

### Reaction priority

Check these conditions from top to bottom. Use the first match so the response is predictable when several needs overlap.

| Condition | Reaction example |
|---|---|
| Sleeping | “Zzz…” |
| Four or more pet clicks in three seconds | “A little space, please!” |
| Hunger at least 70 | “Snack time?” |
| Energy at most 20 | “Can I nap?” |
| Affection or happiness below 30 | “You forgot about me…” |
| Affection at least 75 and happiness at least 60 | “I missed you!” |
| Otherwise | “Hi there!” |

Track recent clicks separately from long-term affection. An ordinary gentle click can add 1 affection, at most once every 10 seconds while awake. Menu and game clicks should never trigger pet reactions.

Test each row with higher conditions absent, including both sides of 70, 20, 30, 75 and 60. Four clicks spanning exactly three seconds trigger annoyance, just over three do not. Check affection at 0, 9 and 10 seconds with gentle clicks. Sleeping and rapid reactions award nothing.

## 5. Games

Build in the order below. The detailed rules are proposed to keep each game small and easy to explain.

| Order | Game | Rules and completion criteria |
|---|---|---|
| 1 | Tic-Tac-Toe | Owner plays X first. The pet chooses a random empty square for O. Reject occupied squares. Check rows, columns and diagonals after each move. A full board without a winner is a draw. |
| 2 | Guess the Number | Pet selects a number from 1 to 100. Allow seven valid guesses. Show higher or lower plus hot for distance 1–5, warm for 6–15 and cold above 15. A correct guess wins. Reveal the answer on loss. Invalid input costs no attempt. |
| 3 | Rock-Paper-Scissors | Owner selects one of three moves. Pet picks randomly. Show both moves and the result. Rock beats scissors, scissors beat paper and paper beats rock. Equal moves draw. |
| 4 | Memory Match | Shuffle eight pairs of shape-drawn pet symbols on a 4 × 4 board. Reveal two different hidden cards per turn. Keep matches visible and briefly show mismatches. Find all pairs within 20 turns to win. |
| Optional | Simplified Ludo | Owner and pet take turns rolling a die on a pet-themed track with one or two tokens each. Agree on track length, captures and finish rules before development. |

Games may be opened while asleep without waking Lumi. Play is a separate care action. While paused, eating or playing a care animation, disable Games and care with an explanation. Each game must offer a fresh round with reset game data. Quitting a game returns to game selection and keeps the application running.

## 6. Technical design and constraints

- Write application code only in C. Use raylib for window management, drawing, timing and input. Target Windows with w64devkit or MinGW.
- Prefer one source file, `main.c`. If readability requires separation, use at most three C source and header files combined.
- Use plain functions, fixed-size arrays, loops, structures and enums. Avoid dynamic allocation in application code, function pointers, threads and complex macros.
- Comment every function and important decision block. Use descriptive names and simple conditions the student can explain.
- Draw the pet, menus, speech bubbles and card symbols using raylib primitives. No image assets are required.
- Configure `FLAG_WINDOW_TRANSPARENT`, `FLAG_WINDOW_UNDECORATED` and `FLAG_WINDOW_TOPMOST` before `InitWindow`. Use `GetTime` for timers. Record the press target, then activate once on a matching release. A right press opens the menu and consumes its release.

At every stage inspect source count, includes, comments, storage and window flags against the constraints above. Test keyboard navigation with Tab, Enter and visible focus, readable text on light and dark surfaces and reduced motion with static effect cues.

### Proposed structure inside main.c

| Data or function group | Responsibility |
|---|---|
| Pet struct | Four stats, position, direction, activity, mood and interaction timers |
| Mood and Activity enums | Separate feelings such as happy or grumpy from actions such as walking or sleeping |
| Screen enum | PET, MENU, STATS, GAME_SELECT, SAVE_ERROR and one screen per game |
| Game structs | Keep each game's board, choices, counters and result together |
| InitializePet, LoadPet, SavePet | Set defaults and manage persistent data |
| UpdateMovement, UpdateStats, UpdateMood | Apply movement, time and reaction rules |
| HandleInput, DrawPet, DrawMenu, DrawStats | Process clicks and draw the active view |
| Per-game reset, update and draw functions | Start a round, process moves and display results |
| main | Set up raylib, run the update and drawing loop, save and close |

### Persistence and error handling

Use `%LOCALAPPDATA%\Lumi\pet_save.txt`. Store one line such as `LUMI 1 20 75 80 50` in table order. Validate the tag, version and exactly four integers in range before applying any. Try missing, truncated, extra, overflowing, out-of-range and unknown-version records. Recover the previous valid backup or use defaults and report recovery. A first launch with neither file is normal. Preserve an unsupported newer version and disable writes to that slot until resolved. Never replace a good backup with a bad primary.

Save every five real running minutes and on normal exit. Start from two different working folders and reopen after a day. Verify identical saved values without offline decay or restored rounds. Block writes during autosave and exit. Expect a visible warning, intact previous data and frozen simulation. Restore access and retry the same snapshot. Resume after autosave or close after exit. Also test Continue unsaved on autosave and Exit without saving on exit. Close during a round and fail twice before retrying. Verify one quit penalty.

## 7. Delivery and acceptance plan

Before each stage, explain the planned change. Supply a complete runnable version for that stage, the exact Windows build command for the chosen installation paths, a short explanation, test steps and likely viva questions with brief answers. Wait for the student's test feedback before starting the next stage.

| Stage | Deliverable | Checkpoint |
|---|---|---|
| Setup | Windows raylib and compiler setup instructions | Compile and run a minimal raylib window |
| 1 | Desktop window, pet drawing and movement | Verify transparency, topmost behavior, animation and screen boundaries. Provide a temporary exit key. |
| 2 | Stats, moods and reactions | Demonstrate timed changes and different reactions using temporary test values |
| 3 | Menu and care actions | Test each care action, stats display, closing the menu and exiting. Mark Games unavailable until Stage 4. |
| 4 | Game selection and Tic-Tac-Toe | Test wins, losses, draws, invalid moves, replay and quitting |
| 5 | Remaining core games in order | Test hints, all move combinations, card matching and one happiness adjustment per round |
| 6 | Save/load and polish | Test first launch, restart, damaged save data, failed writes and menu placement near edges |

**Release check** — Run the final build on Windows from a clean project folder using the documented setup. Demonstrate the full care, game and restart sequence. Record any platform-specific limitations.

## 8. College report outline

1. **Aim** — Create an interactive desktop pet and demonstrate core C programming concepts.
2. **Features** — Describe movement, care, reactions, mini-games and saved progress.
3. **Modules** — Explain drawing, input, timers, game logic and file handling.
4. **Flowchart** — Start → initialize window and defaults → load stats → read input → update pet and active screen → draw → repeat. Check exit before routing input. On exit, save stats and close.
5. **Testing** — Include screenshots, expected results and actual results for each checkpoint.
6. **Limitations** — Discuss primary-monitor support, transparent window input behavior, simple game opponents and local saves.
7. **Future scope** — Consider Ludo, multiple pets, customization and multi-monitor movement.

## 9. Decisions still open

- Trial 128 pixels with raylib shapes. Final size, palette, pixel styling, drag distance, idle weights, demo multiplier and resource budgets await student testing. Confirm work-area detection and margin handling on Windows.
- Review stat timing, reaction thresholds and game difficulty during testing.
- Decide whether to include Ludo after the four required games work.
