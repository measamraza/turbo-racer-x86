# Turbo Racer x86 — Console Racing Game in MASM Assembly

![x86 Assembly](https://img.shields.io/badge/Language-x86%20Assembly%20(MASM)-blue)
![Irvine32](https://img.shields.io/badge/Library-Irvine32%20%2B%20Win32%20API-lightgrey)
![Platform](https://img.shields.io/badge/Platform-Windows%20(Win32)-0078D6?logo=windows&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)

A full-featured 32-bit **x86 MASM Assembly** arcade racing game built from scratch for the Windows Console (`120×30`) using **Irvine32** and direct **Win32 API** calls. Race against 4 AI opponents across two themed circuits with dynamic power-ups, procedural sound effects, live rankings, and persistent high scores.

---

## Gameplay Preview

![Turbo Racer x86 Gameplay — Level 1 Grassy Circuit & Level 2 Desert Canyon](assets/gameplay.gif)

---

## Features

- **Custom 120×30 Console Rendering Engine** — smooth `~28.5 FPS` (`35 ms` tick) frame loop with zero-flicker cursor management, color-coded ASCII cars, scrolling track striping, and roadside scenery
- **Two Multi-Lap Circuits**
  - **Level 1 — Grassy Circuit** (wide 44-column track, 8 coins per lap)
  - **Level 2 — Desert Canyon** (narrower 32-column track, 14 coins per lap, denser obstacles)
- **5-Car Live Racing** — compete against 4 AI opponents across **3 laps per level** with real-time standings (`1:YOU 2:PRP ...`)
- **Power-Ups & Hazards**
  - **Coins** (`+10` score)
  - **Speed Boosters** (`>>`, ~3 seconds turbo burst)
  - **Shield Power-Ups** (`<>`, absorbs collision damage)
  - **Obstacles** (`|#|`, avoid or shield through)
- **Procedural Win32 Audio** — distinct `Beep` API sound effects for clicks, errors, coins, boosts, shields, crashes, wall bumps, lap completions, and race finish (toggleable mute)
- **Accurate Race Timer & Pause** — pause freezes elapsed race time cleanly without drift
- **Difficulty Modes** — `Normal` and `Hard` AI behavior
- **Persistent High Scores** — automatically loads and updates `highscore.txt` via Win32 file I/O
- **Complete Menu Flow** — start screen, instructions screen, player name validation/entry, live HUD, and race summary

---

## Controls

| Key | Action |
|---|---|
| `A` / `D` | Steer left / right |
| `W` / `S` | Gear up / down (speed control) |
| `P` | Pause / resume race |
| `M` | Toggle sound ON / MUTE |
| `X` | Quit current race to menu |

---

## Build & Run (Windows)

### Prerequisites
- **Visual Studio 2022** (or Build Tools) with **Desktop development with C++** (includes MASM `ml.exe` & `link.exe`)
- **Irvine32** library (e.g., `D:\Irvine` containing `Irvine32.inc` and `irvine32.lib`)

### Option 1: Command Line (`build.bat`)

```powershell
git clone https://github.com/measamraza/turbo-racer-x86.git
cd turbo-racer-x86

# Optional: override defaults if installed elsewhere
$env:IRVINE_DIR = "C:\Irvine"
$env:VS_VCVARS  = "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars32.bat"

.\build.bat
.\turbo_racer.exe
```

### Option 2: Visual Studio
1. Open [`Project.sln`](Project.sln) in Visual Studio 2022.
2. Select **Release | Win32** (or **Debug | Win32**).
3. Update the Irvine include/library directory in project properties if not at `D:\Irvine`.
4. Build and run (`Ctrl + F5`).

---

## Repository Structure

| Path | Description |
|---|---|
| [`src/turbo_racer.asm`](src/turbo_racer.asm) | Complete 32-bit x86 MASM game engine (~110 KB) |
| [`assets/gameplay.gif`](assets/gameplay.gif) | Live gameplay capture of Grassy Circuit & Desert Canyon |
| [`build.bat`](build.bat) | One-command MASM assemble & link script with configurable paths |
| [`Project.sln`](Project.sln) / [`Project.vcxproj`](Project.vcxproj) | Visual Studio 2022 Win32 MASM project files |

---

## License

MIT License — Copyright (c) 2026 Muhammad Measam Raza. See [`LICENSE`](LICENSE).
