<div align="center">

# Echoes of Yesterday
### 昨日回声

*Record your past. Cooperate with it. Escape a facility where time itself has gone wrong.*

**English** · [简体中文](README.zh-CN.md)

![Engine](https://img.shields.io/badge/engine-Godot%204.7.2-478CBF?logo=godotengine&logoColor=white)
![Platform](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6?logo=windows&logoColor=white)
![Source version](https://img.shields.io/badge/source-v0.7-2EA043)
![Content](https://img.shields.io/badge/campaign-3%20chapters%20and%20epilogue%20%2F%2011%20levels-8957E5)
![CI](https://github.com/Balsam1213/echoes-of-yesterday/actions/workflows/ci.yml/badge.svg)

**[⬇ Download the latest build](https://github.com/Balsam1213/echoes-of-yesterday/releases/latest)**

</div>

---

## What is this?

**Echoes of Yesterday** is a 2.5D isometric pixel-art puzzle game built with Godot 4 and GDScript. You are trapped in an underground research facility where time has started to misbehave. Your only tool is a portable time recorder: **record a stretch of your own movement, and a translucent echo of your past self will replay it exactly** — holding down switches, pressing buttons, opening doors — while you are free to act in the present.

Every puzzle asks **what did you do, and when?** An echo follows its recorded route. You decide when to launch it and, at a waiting station, when to release it. Up to three echoes can share a room with your present self.

The eight-level campaign takes you from your first echo to the heart of the core laboratory. Clearing level 8 unlocks a three-level epilogue in level select, where your echoes wait at stations until you or another echo releases them.

![Phase Corridor screenshot](media/phase-corridor.png)

The campaign and epilogue share an industrial lab palette, with continuous walls and metal flooring. Each mechanism has its own silhouette, and recording zones, interference fields, paradox fields, and exits use distinct floor markings. [View the eight campaign levels](media/campaign-gallery.webp)

## The core loop

1. **Observe** the room and its mechanisms.
2. **Record** (R) a stretch of movement. In levels 4–11, start inside the marked recording zone. Ending a recording returns you to its starting position.
3. **Replay** (Space) — an echo spawns at the recording start and repeats your route frame by frame, then *parks* at its final position, still operating whatever it stands on.
4. **Cooperate** — a switch held by your echo stays held while you walk through the door it opened.
5. Only the most recent recording is kept; fire an echo before recording the next route. **X** deletes your newest echo when plans change, **Backspace** resets the whole room.

Replays are driven by a fixed 60 Hz physics tick, so they are deterministic regardless of display frame rate — an echo is a *schedule*, and you can measure it using the faint trajectory line every echo leaves behind.

## Features

- **Deterministic time replay** — echoes re-run recorded movement *and* recorded interactions (E-presses) on the same frames they happened, at 60 Hz physics timing.
- **Up to three echoes at once.** The limit varies by level, and each echo spawns where its recording began.
- **Mechanisms across the campaign and epilogue** include pressure switches, security doors, time locks, interference fields, pulse pads, energy cores, toggle barriers, sequence gates, recording zones, phase gates, paradox fields, waiting stations, and release plates. Individual levels combine them into timed windows, ordered sequences, and doors that require several conditions.
- **Escalating puzzle grammar**: route planning → launch timing → multi-echo scheduling → and finally *presence scheduling*: in a paradox field, you and your past cannot share the same space — someone has to wait.
- **Visible, teachable failure**: echoes shatter in interference fields, dissolve in paradox fields, and get rejected by sequence gates — every rule is taught by letting you safely break it. No hidden passwords, no pixel hunts.
- **Trajectory afterglow** — every replay leaves a faint trace you can measure against.
- **Recording and replay feedback** — four-direction character animation, distinct cues for important actions, and on-screen countdowns for the time lock and the finale's blackout window.
- **Lab audio** — all eleven levels share a quiet ambience loop. The pause menu has separate controls for sound effects and ambience.
- **Progress-friendly level select** — replay anything you have completed, or jump straight back to your furthest reached level; progress is autosaved.
- **Hand-authored isometric rooms** (diamond-down 64×32 grid) with Y-sorted cubes, camera limits, and a 640×360 pixel-art presentation.

## Chapters and epilogue

| Chapter | Levels | New mechanics | Puzzle focus |
| --- | --- | --- | --- |
| **I · Awakening** (苏醒) | 1–3 | Recording/echoes, pressure switch, security door, time lock | The core loop; holding switches with echoes; 10-second time-lock sprints |
| **II · Time Anomaly** (时间异常) | 4–6 | Interference fields, pulse pads, energy cores, toggle barriers, sequence gates | Route planning around hazards; instant-trigger pads; recorded interactions; order-sensitive mechanisms; multi-echo scheduling |
| **III · Echoes of Yesterday** (昨日回声) | 7–8 | Phase gates, paradox fields, core-driven phase locks, dual countdown finale | Presence scheduling — you and your past cannot share the same space; firing echoes from the *other* side; a 10-second blackout × 10-second time-lock final sprint |
| **Epilogue** (下一次记录) | 9–11 | Waiting stations and release plates | Pause echoes along their routes and coordinate their release across corridors |

Level names: 1 First Echo · 2 Double Action · 3 Different Paths · 4 Time Interference · 5 The Repeated Experiment · 6 The Runaway Zone · 7 The Phase Corridor · 8 The Echo of Yesterday.

## Controls

| Key | Action |
| --- | --- |
| `W A S D` | Move (8 directions) |
| `R` | Start / stop recording (30 s max). Start inside the recording zone in levels 4–11. |
| `Space` | Replay the latest recording as an echo |
| `X` | Delete the newest echo |
| `E` | Interact (energy cores and similar) |
| `Backspace` | Reset the level (echoes, mechanisms, position) |
| `Esc` | Pause menu (resume / restart / level select / quit / audio volume) |

## Download & play

1. Download the Windows ZIP with all eleven levels, including the epilogue, from the [latest release](https://github.com/Balsam1213/echoes-of-yesterday/releases/latest).
2. Unzip and run `EchoesOfYesterday.exe` (Windows 10/11 64-bit, nothing to install).
3. If Windows SmartScreen warns about an unrecognized app: this build is not code-signed — click **More info → Run anyway**. Full details are in `操作说明.txt` inside the zip (Chinese, with per-level hints).

## Building from source

1. Install [Godot 4.7.2](https://godotengine.org/download) (developed and tested on 4.7.2 stable).
2. Open `EchoesOfYesterday/project.godot` in the editor and press **F5**.
3. CLI equivalents used by this repo:

```bash
# import assets, then run windowed regression and smoke tests
godot --headless --path EchoesOfYesterday --import
timeout 600 godot --path EchoesOfYesterday -s tools/regression_m7.gd
timeout 600 godot --path EchoesOfYesterday -s tools/regression_v06.gd
timeout 600 godot --path EchoesOfYesterday -s tools/smoke_level08.gd
timeout 600 godot --path EchoesOfYesterday -s tools/smoke_epilogue.gd

# export the Windows build with the Godot export templates installed
mkdir -p build
godot --headless --path EchoesOfYesterday --export-release "Windows Desktop" "$(pwd)/build/EchoesOfYesterday.exe"
```

## Development

The game is developed AI-pair style against a self-contained documentation system:

```
Echoes of Yesterday/
├── docs/            # 00–20: requirements, tech design, per-level designs, test baseline
├── logs/            # devlog / changelog / issues (append-only history)
├── EchoesOfYesterday/
│   ├── scenes/      # levels, mechanisms, player, echo, UI
│   ├── scripts/     # player / echo / recording / interaction / level / save / ui / core
│   ├── tools/       # build_level_*.gd, regression_*.gd, smoke_*.gd, seal audit, probes
│   └── assets/      # lab, character and mechanism art, plus audio
└── .agents/skills/echoes-of-yesterday-dev/   # project skill: contracts, isometric rules, hard rules, workflows
```

- **docs/00–20** are the single source of truth (requirements → tech design → per-level design → test baseline), with a deviation registry for every decision that broke the original plan.
- **Every change to core mechanics must pass the automated suites** with coverage for recording and replay, chapter 2 and 3 mechanisms, v0.6 feedback, the level 7 seal audit, and end-to-end tests for all eleven levels. Logs must stay free of `SCRIPT ERROR`.
- **`.agents/skills/echoes-of-yesterday-dev/`** encodes the project's hard rules (60 Hz determinism, isometric layout law, footprint collisions, mechanism contracts, seal audits) so new work reuses the existing systems instead of reinventing them.
- Day-to-day workflow lives in `docs/07`; the changelog in `logs/changelog.md` tracks every user-perceivable change.

## Roadmap

- [x] Shared lab art and visual identities for mechanisms across all eight levels
- [x] Four-direction character art, sound effects and lab ambience
- [ ] Gamepad support
- [ ] Code signing (removes the SmartScreen warning; options under evaluation)
- [x] Three-level epilogue and echo waiting stations

## License

© 2026 Balsam1213. All rights reserved.
