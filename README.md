# Lumi · Windows desktop pet

Lumi is a small fox with mint wings and a crescent marking. It walks along the bottom of your desktop, just above the taskbar. Hover to stop it, click to pet it, or open its menu to feed it and play a game. The character and its animations are drawn in C with raylib.

![Lumi walking to the right on a Windows test desktop](Lumi-Windows/Lumi/checkpoints/1.3/walking-right.png)

## Run Lumi on Windows

**On your desktop:** [Download the Windows build](https://github.com/Noler17/Lumi/raw/refs/heads/main/Lumi-Windows/Lumi-Release.zip), extract the ZIP, and open **Lumi.exe**.

**In VS Code with live terminal output:** Clone or download this repository and open its root folder in VS Code. With Microsoft's C/C++ extension installed, open **Run and Debug**, select **Run Lumi in terminal**, and click the green **▶**. The terminal shows Lumi's needs in order: hunger, happiness, energy, affection. Choose **Menu → Exit** to see the save message.

## Try it

| Action | What happens |
| --- | --- |
| Click Lumi or press Space | Lumi reacts to petting. Several rapid clicks get a different response. |
| Drag Lumi above the taskbar | When walking resumes, Lumi gradually returns to the bottom. |
| Right-click or press M | Open the care menu to feed, play, sleep, check stats, or choose a game. |
| Open Games | Play Tic-Tac-Toe, Guess the Number, Rock-Paper-Scissors, or Memory Match. The outcome changes happiness. |
| Press P or R | Pause the simulation or toggle reduced motion. |

Click Lumi first to give it keyboard focus. Progress saves every five minutes and on exit under `%LOCALAPPDATA%\Lumi`.

## Development history

The first Git commit captured an existing project. The checkpoint folders preserve the earlier development sequence, including runnable builds, verification scripts, screenshots, and logs.

| Milestone | Changes |
| --- | --- |
| Windows setup | Built a small crescent window to verify GCC, raylib, and desktop scaling. |
| Stage 1 · Desktop | Added a transparent, borderless, always-on-top window. Drew the fox, animated its blink and walk, and added dragging, hover stops, and edge handling. |
| Stage 2 · Personality | Added four timed needs, mood priorities, click reactions, speech, pause, and demo-speed controls. |
| Stage 3 · Care | Added keyboard-accessible menus, a stats panel, feeding, play, sleep, and visual responses. |
| Stage 4 · First game | Introduced game selection, Tic-Tac-Toe, replay, and a shared rule that applies each round's result once. |
| Stage 5 · Four games | Added Guess the Number, Rock-Paper-Scissors, and Memory Match with input, scoring, and end-of-round checks. |
| Stage 6 · Persistence | Added versioned saves, backup recovery, autosave and exit handling. Recorded Windows demonstrations, display checks, and a five-minute resource run. |
| Bottom-edge walking | Changed the default route to follow the usable desktop's bottom edge and return there after dragging. |
| Terminal and VS Code | Added a console build with live output and launch configurations for both the repository root and inner source folder. |
| Public project page | Added this overview, run instructions, and a guide to the checkpoint and Git histories. |

Read the [block-by-block verification notes](Lumi-Windows/Lumi/Checks.md) for observed Windows behavior, simulated checks, and remaining test limits. Browse the [checkpoint files](Lumi-Windows/Lumi/checkpoints), the [first published commit](https://github.com/Noler17/Lumi/commit/6fbb9f32a768508d93bd0aedb474c1434fcd27a3), or the [complete Git commit history](https://github.com/Noler17/Lumi/commits/main/).

## Explore the code

- [main.c](Lumi-Windows/Lumi/main.c) runs the window, draws the character and menus, and handles input.
- [pet.c](Lumi-Windows/Lumi/pet.c) implements care rules, games, and persistence. [pet.h](Lumi-Windows/Lumi/pet.h) defines their shared types and interfaces.
- [Build instructions](Lumi-Windows/Lumi/README.md) cover both Windows executables. The [architecture](Lumi-Windows/Lumi/Architecture.md) and [program flow](Lumi-Windows/Lumi/Flow.svg) explain how the pieces fit together.
