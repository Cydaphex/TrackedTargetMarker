# TrackedTargetMarker

**Addon for ArcheAge Classic** — by Kraken & Cydaphex

Overhead markers for the targets you track and the targets they're targeting.
Drop a clear symbol above a tracked unit and a second symbol above whatever
that unit is currently targeting — so you can follow a target and instantly see
who they're on (great for assisting, peeling, and focus-firing).

## Features

- **Two overhead markers:**
  - One above your **tracked target**.
  - One above **that target's target**.
- **Fully customizable** per marker — pick the symbol, color, and size
  independently for each.
- Symbol presets: `▼ ● ◆ ★ ♥ × ◎ ▲ ○ ■`.
- **Floating "TTM" button** (always visible) — click to open/close the settings
  panel. **Shift + drag** to reposition it; its spot is remembered.
- The button glows green while the settings panel is open, grey when closed.
- Settings persist between sessions.

## Installation

This addon is published on the [Classic Addon Manager](https://github.com/classic-addon-manager) —
install it from there. To install manually:

1. Copy the `TrackedTargetMarker` folder into your ArcheAge addons directory
   (e.g. `Documents\AAClassic\Addon\`).
2. Open `addons.txt` in that directory and add a new line: `TrackedTargetMarker`
3. Launch the game, or `/reloadui` if already in-game.

## Usage

1. Click the **TTM** button to open settings.
2. Choose the symbol, color, and size for the tracked-target marker and the
   target's-target marker.
3. Close settings — markers appear overhead as you track targets.

> **Note:** Settings are stored through the Classic Addon Manager's settings
> system (`api.GetSettings` / `api.SaveSettings`), so there's no settings file
> to ship or back up — fresh installs start cleanly with sensible defaults.
