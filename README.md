# Coffee Cafe Incremental

A cozy **Godot 4** incremental game vertical slice built for **Android (ARM64)** with native touch support.

## Vertical Slice Features

- **Touch-First Active Brewing**: Tap anywhere on the cafe counter (supports multi-touch on Android and mouse clicks on desktop) to brew coffee with animated squash-and-stretch cup feedback, rising steam wisps, tap ripples, and floating `+$` popups.
- **Barista Flow Combo**: Rapid tapping builds the Flow meter up to **2.5x** tap value.
- **Customer Order Tickets**: Short-term cup goals with instant bonus tip rewards.
- **Cafe Upgrades (`1x` / `10x` / `MAX`)**: Burr Grinder, Auto Dripper, Barista Apprentice, Dual-Boiler Machine, Pastry Display Case, and Micro Roastery.
- **Unlockable Coffee Menu**: Progress from *House Drip* to *Double Espresso*, *Caramel Latte*, *Matcha Oat Cortado*, and *Nitro Cold Brew*.
- **Golden Roast Prestige**: Reset a run once you reach `$2.50K` earned to roast Golden Beans (`+20%` permanent global revenue per bean).
- **Persistent Saves & Offline Earnings**: Auto-saves to `user://coffee_cafe_save.json` (and on Android pause/focus-out) with up to 4 hours of offline cafe income.

## Project Structure

- `project.godot` — Godot 4.7 portrait mobile configuration (`720x1280`, `GL Compatibility`, Android touch settings).
- `scenes/main.tscn` — Main portrait UI scene.
- `scripts/game_state.gd` — Autoloaded economy, recipe, upgrade, customer order, prestige, and persistence engine.
- `scripts/cafe_stage.gd` — Custom-drawn interactive touch brew station.
- `scripts/main.gd` — Mobile-friendly responsive UI with Android safe-area padding.
- `tests/test_game_state.gd` — Headless GDScript unit test suite.
- `export_presets.cfg` — Android ARM64 (`arm64-v8a`) APK export preset.

## Running Headless Tests

```bash
godot4 --headless --script res://tests/test_game_state.gd
```

## Building the Android ARM64 APK

1. Ensure Godot 4.7.2 export templates and Android SDK (`ANDROID_HOME`) are configured.
2. Export the APK:

```bash
mkdir -p build
godot4 --headless --export-debug "Android ARM64" build/coffee-cafe-incremental-arm64.apk
```
