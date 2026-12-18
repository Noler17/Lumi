# Lumi | Design and development process

[Architecture](Architecture.md) · [Flowchart](Flow.svg) · [Requirements](Desktop-Pet-PRD.md)

## Design the smallest complete interaction first

Use the concept art as a reference. Begin with a front three-quarter view drawn from ellipses, triangles and circles. Preserve three recognizable features at desktop size — tall ears, mint wings and the crescent. Try a 128-pixel character first. Check it against a white document and a dark background. Keep the graphical style open until the student sees it moving.

1. Mark a fixed point between the paws. Draw each part relative to that point so a blink or tail wag never makes the whole window jump.
2. Test idle, walk and sleep silhouettes. Mirror the walking pose. Alternate paw offsets, bob the body slightly and close the eyes briefly on a timer.
3. Reuse those poses with different faces. Draw effects separately and test the largest one near each display edge. Keep speech readable above or beside the pet.
4. Demonstrate walking → hover pause → click → expression and spell → idle → walk. Only then add extra poses such as flight or a victory hop.

| Trigger | Visible response | End condition |
|---|---|---|
| Gentle click when happy | Smile, hearts and short greeting | Hearts fade, bubble clears |
| Four rapid clicks | Annoyed face and tiny zigzag spark | Reaction timer expires |
| Hunger at least 70 | Drooping ears and food request | Recheck after care |
| Feed | Chewing and green leaves | Eating completes |
| Play | Hop toward a star | Star disappears |
| Sleep | Closed eyes and blue shield | Wake or resume care |
| Win | Star burst on result screen | One burst per win |

Use the PRD for required cues and trial tuning. Prioritize sleep over clicks and rapid clicks over ordinary reactions. Clear transient overlays on screen changes.

## Build in six stages

Before each stage, explain what will change. Keep a runnable copy of the last accepted stage. Deliver complete commented C, the exact Windows compile command for the installed paths, a plain-language walkthrough, a test checklist and short viva answers. Pause for student testing before moving on.

**Setup** — Confirm that GCC and raylib target the same Windows architecture. Compile a plain window with a temporary exit key before adding transparency. Record compiler version, library paths and display scaling.

| Stage | Build order | Evidence needed to move on |
|---|---|---|
| 1 · Desktop | Window flags → static Lumi → blink → walk → edge handling | Other windows show through, Lumi stays above them, stops on hover and remains reachable at all four edges. Test Esc and Alt+F4. Run FR-09 and the PET portion of FR-11 now. Repeat FR-11 for each new panel or effect when introduced. |
| 2 · Personality | Stat clocks → mood priority → click history → speech and hearts | Try hunger 69 and 70 with normal energy. Check reaction on fourth rapid click and after the three-second window. Compare the PRD clock cases at two frame rates and test pause and demo speed. |
| 3 · Care | Menu → stats → Feed, Play, Sleep → magic → Exit | From hunger 80, one Feed gives 55. Sleep restores energy. Back restores position. Opening the menu never triggers an item. Check refusals, sleep menu and zero-energy feeding. Show Games as unavailable for now. |
| 4 · First game | Selector → common round result → Tic-Tac-Toe → replay | Test occupied cells, both diagonals, a full-board draw and a last-cell win. Leaving a finished win adds no penalty. |
| 5 · Remaining games | Guess the Number → Rock-Paper-Scissors → Memory Match | Test each separately using the cases below. Repeat the Stage 4 reward tests in every game. |
| 6 · Memory and polish | Save and load → failure handling → window and animation review | Restart with identical stats. Try missing, truncated and invalid records. Simulate write failure, then retry. Repeat FR-11 and run FR-12. Verify backup recovery, autosave and exit retries per PRD. |

## Stage 5 test cases

- **Guess the Number** — Use a temporary known secret of 50. Try 45, 44, 35 and 34 to check hot, warm, warm and cold. Try invalid text. Winning on attempt seven must count.
- **Rock-Paper-Scissors** — Force each of the nine combinations during testing. Expect three wins, three losses and three draws across the set.
- **Memory Match** — Click one card twice, then try a third card during a mismatch delay. Neither should spend another turn. Match the final pair on turn 20 and verify a win.
- **Shared scoring** — Start at happiness 60 for each isolated test with no timer tick. Win gives 70, loss 57, quit 58 and draw 60. Wait ten frames and check again. Replay starts with fresh game state and unchanged happiness.

## Final demonstration

Launch with known stats, show movement, trigger a hunger message, feed Lumi, verify the new value, play a round and show the happiness change. Exit through the menu and reopen immediately. Record expected and actual results plus screenshots for the report. Remove temporary test overrides before the final build. Keep Ludo and extra flight animations optional until the required demonstration passes.

## Block checklist

Work in order within one chat. Explain the next change and its checks before editing. Build with the strict flags in [Checks](Checks.md). For each block record the version, test inputs, expected and actual results and any pending cases. Rerun earlier checks affected by the change plus launch and exit. Keep a runnable copy with source and logs before the next block. Stop on failed or unverified required checks. At each stage boundary deliver the walkthrough, build command, tests and viva answers and wait for student feedback in the same chat.

| Block | Scope | Required evidence before moving on |
|---|---|---|
| 1.1 | Ordinary baseline then transparent borderless test window, FR-01 | Keep the known crescent. See light and dark applications through the background. Verify no frame, no focus stealing, topmost over a normal window, Esc and Alt+F4 exit cleanly. |
| 1.2 | Work area and input, FR-09 and PET part of FR-11 | Verify the architecture calibration at 100% and 150% on Windows. Drag to all four corners, test 4 vs 5 pixels, margin clicks, release outside and focus loss. Use a temporary click counter until Stage 2. |
| 1.3 | Shape drawing, FR-08 | Check the three identifying features on light and dark backgrounds, a stable anchor, mirrored walk and readable idle and sleep poses. |
| 1.4 | Movement, FR-02 | Observe blink, travel, rest, edge turns and hover stop. R stops automatic travel while drag works. Test actual window bounds again during movement. |
| 2.1 | Needs, FR-03 and FR-10 | Run PRD clock examples at both rates with controlled elapsed inputs. Test 0 and 100, pause across a tick, suspend, demo entry and restore. |
| 2.2 | Mood, FR-04 and FR-08 | Run all reaction thresholds and cooldown cases. Compare identical random samples for weighted choices. Verify same pose with distinct faces, speech expiry, hearts and rapid spark at screen edges. |
| 3.1 | Menu and Stats, FR-05 | Try mouse and keyboard, nested Back, paused state, sleep, focus loss, corner placement and exact position restoration. Confirm no opening click activates an item. |
| 3.2 | Care and magic | Run every PRD refusal and reward including repeated Sleep. Check energy 0 during chewing, care across a panel, effects at affection 50 and 75, static cues, disabled Games and menu Exit. |
| 4.1 | Selector and scoring, FR-06 | Run every shared result from 60, also clamp at 0 and 100. Back from an empty selector costs nothing. Test repeated finish and closing before and after results. |
| 4.2 | Tic-Tac-Toe | Cover all eight winning lines, loss, invalid square, last-cell win, draw and replay. Check pet moves use empty cells only. |
| 5.1 | Guess | Run Stage 5 cases plus 1, 100, empty input, overflow, out-of-range and seventh wrong answer. |
| 5.2 | Rock-Paper-Scissors | Run all nine outcomes and check a held button cannot reroll. |
| 5.3 | Memory | Verify eight pairs, matched picks, mismatch delay, Back during delay, win and loss on turn 20. |
| 6.1 | Persistence, FR-07 | Use isolated files. Run all PRD corruption cases plus missing directory, newer version, changed writer, interrupted replacement, demo restart and a dated save with unchanged stats. |
| 6.2 | Failure recovery | Trigger actual failed writes, autosave at 299 vs 300 seconds, Retry twice, Skip, exit during warning, and close mid-round. Check backup contents and one penalty after restart. |
| 6.3 | Release, FR-11 and FR-12 | Run the full demonstration from a clean build. Repeat every panel at edges and both scales. Record CPU and memory every minute for each five-minute scenario, compare first and last samples and investigate sustained growth. Remove test switches. |

For every game run the shared result checks for reachable outcomes, instructions, keyboard play, fresh replay, quit and panel bounds. For each panel check Tab order in both directions, visible focus, Enter, Esc, readable contrast and reduced motion. Distinguish simulated clocks and forced game choices from observed Windows behavior. Never mark a simulated display scale as a real Windows pass. If a scale is unavailable, request the student's measurement at that checkpoint.
