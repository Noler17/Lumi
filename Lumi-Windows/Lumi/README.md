# Lumi · Desktop Pet

Lumi is a Windows desktop companion drawn with C and raylib. Right-click the fox to feed it, play with it, let it sleep, inspect its needs, or open four mini-games.

## Run or rebuild on Windows

Launch `Lumi.exe` from the project or the release ZIP. To build from source, open PowerShell in the folder with `main.c`, `pet.c` and `pet.h`. These paths use the installed w64devkit 2.12.1 and raylib 6.2. Adjust the tool root if your copies are installed elsewhere.

```powershell
$tools = 'C:/Users/NOOHH/AppData/Local/LumiTools'
$ray = "$tools/raylib-6.2_win64_mingw-w64"
& "$tools/w64devkit/bin/gcc.exe" -std=c11 -Wall -Wextra -Werror -mwindows main.c pet.c -I "$ray/include" -L "$ray/lib" -o Lumi.exe -lraylib -lopengl32 -lgdi32 -lwinmm
if ($LASTEXITCODE) { throw 'Compile failed' }
.\Lumi.exe
```

Lumi opens above ordinary windows and keeps the current application's keyboard focus. Click the fox before using its shortcuts.

Lumi starts at the bottom of the usable desktop, just above the taskbar, and walks left and right along that edge. You can drag Lumi higher up. When walking resumes, Lumi gradually heads back down.

## Show terminal output during the viva

From this folder in the VS Code PowerShell terminal, run:

```powershell
.\Lumi-Terminal.exe
```

The fox opens on the desktop and the terminal displays startup details, needs, menu actions, and saves. The four values on the `Needs:` line are hunger, happiness, energy, and affection. To rebuild this launcher, use `-mconsole` and `-o Lumi-Terminal.exe` in the build command above.

| Control | Action |
|---|---|
| Left-click or Space | Pet Lumi |
| Drag from the fox | Reposition Lumi |
| Right-click or M | Open Menu |
| P | Pause or resume |
| R | Toggle reduced motion |
| D | Toggle demo speed for stat clocks |
| Tab, Shift+Tab, Enter | Move focus and activate a control |
| Arrows | Move through Tic-Tac-Toe and Memory Match |
| Digits and Backspace | Enter or edit a guess |
| Esc | Close a panel or exit from the pet |
| Alt+F4 | Request exit |

Normal saves are under `%LOCALAPPDATA%\Lumi`. Lumi autosaves every five minutes and saves on exit. Demo mode restores the normal stats and timers when switched off. If a save fails, choose Retry or the option to continue or exit without saving.

## Design documents

[Requirements](Desktop-Pet-PRD.md) · [Architecture](Architecture.md) · [Program flow](Flow.svg) · [Checkpoints, evidence and viva answers](Checks.md) · [Original planning handoff](START-HERE.md)
