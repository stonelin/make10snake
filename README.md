# Make-10 Snake (凑十小蛇)

English | [简体中文](README_ZH.md)

**Make-10 Snake** is a kid-friendly, cross-platform number-sense educational arcade game built with **Godot 4.7+ (GDScript 2.0)**. Designed for early primary school learners (ages 6–8), it turns mental arithmetic — Make-10 bonds, dynamic 7–20 addition, and 0–20 mixed addition & subtraction — into a playful, frustration-free snake adventure.

---

## Key Features

- **Multiple Play Modes**
  - **Adventure (12 Stages)**: Progressive speed, moving fruits, and fading ten-frame visual scaffolding.
  - **Endless Mode**: Dynamic scaling, hunger timer, automatic progress snapshot & resume, and a **10-minute eye-rest guard** (5-minute cooldown with 2-digit multiplication Parent Unlock).
  - **Dynamic Target (7–20)**: Random targets between `7` and `20` with a brief target-intro animation and top-center target banner (both Stage & Endless).
  - **Add & Subtract Mix (0–20)**: Random targets between `0` and `20` mixing positive fruits and purple subtraction fruits (both Stage & Endless).
  - **Adaptive Weakness Practice**: Tracks per-number accuracy & response time using Laplace smoothing to gently reinforce tricky number bonds.
- **Collection, Skins & Leaderboards**
  - **12 Unlockable Snake Skins** (all unlockable through general gameplay milestones — even Endless-only players can unlock everything!).
  - **4 Clean Arena Backgrounds** (Sunny Orchard, Sunny Beach, Sakura Meadow, Snow Wonderland).
  - **9-Fruit Make-10 Collection Book** & **Per-Mode Top-10 Leaderboards**.
- **Bilingual UI (ZH / EN)**
  - One-click live switching between **Simplified Chinese** and **English** from the top-right corner or Settings.
- **Multi-Platform Controls**
  - **PC (Windows / Web)**: Mouse-follow steering, WASD / Arrow keys, Space / Left-click to dash, `F11` / `Alt+Enter` fullscreen toggle.
  - **Mobile (Android / Mobile Web)**: Floating or fixed touch joystick + dedicated Dash button.

---

## Project Structure

```text
.
├── make10_snake_godot/          # Godot 4.7+ project root
│   ├── project.godot
│   ├── export_presets.cfg       # Web / Android / Windows export presets
│   ├── scenes/                  # Main scene
│   ├── scripts/
│   │   ├── autoload/            # GameData, SaveManager, I18n, WeaknessTracker, AudioManager, GameManager
│   │   ├── entities/            # SnakeEntity, FruitEntity
│   │   ├── resources/           # Typed Resource classes
│   │   └── *.gd                 # GameWorld, GameHUD, MainMenuUI, CandyJoystick, DashButton, RestGuardOverlay
│   ├── assets/                  # Sprites, backgrounds, audio, subsetted Noto Sans SC font
│   └── tests/test_runner.gd     # Headless automated test suite
├── docs/                        # Game design, art, audio & asset pipeline docs
├── tools/                       # Asset ingestion, curation & font/Colab helper scripts
├── config.example.env           # Local path / deployment config template (copy to .env.local)
├── CONTRIBUTING.md
└── LICENSE
```

---

## Getting Started

### Prerequisites
- **Godot 4.7+** (Standard GDScript version)
- *(Optional)* Python 3.10+ with `Pillow` & `fonttools` if you plan to re-ingest custom assets or regenerate the CJK font subset.

### Run Locally
1. Open `make10_snake_godot/project.godot` in Godot 4.7+.
2. Press `F5` to run.

### Run Automated Headless Tests
```bash
godot --headless --path make10_snake_godot --script res://tests/test_runner.gd
```

### Export Builds (CLI)
```bash
# HTML5 Web
godot --headless --path make10_snake_godot --export-release "Web" make10_snake_godot/build/web/index.html

# Windows Desktop
godot --headless --path make10_snake_godot --export-release "Windows Desktop" make10_snake_godot/build/windows/Make10Snake.exe

# Android APK
godot --headless --path make10_snake_godot --export-debug "Android" make10_snake_godot/build/android/Make10Snake.apk
```

### Local Machine & Deployment Config
Copy `config.example.env` to `.env.local` (git-ignored) if you use local asset pipelines or server deployment scripts. Never commit personal paths, keystores, or server credentials.

---

## License
- Code & docs are licensed under the [MIT License](LICENSE).
- Bundled subsetted font `NotoSansSC-Subset.ttf` is derived from Google's **Noto Sans SC** under the SIL Open Font License 1.1.
