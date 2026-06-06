# Window Scaling and Display Mode

**Status:** Implemented
**ADR:** [ADR-0009](../adr/0009-window-scaling-and-fullscreen-debug-windowed.md)

## Problem

The game window was opening at the native render resolution (`640×360`), far too
small to play on a modern display. The retro look is produced by rendering at low
resolution and upscaling — but that upscaling was never configured.

## Goal

Keep rendering at `640×360`; present it scaled up to fill the display while
preserving the 16:9 aspect ratio. Release builds open fullscreen; debug builds
open windowed at `1280×720` for comfortable development.

## Changes

### `boomer-shooter-game/project.godot`

- `[autoload]` section: register `DisplayManager` pointing at
  `res://scripts/autoload/display_manager.gd`.
- `[display]` section additions:
  - `window/size/window_width_override=1280` — initial window width (2× base)
  - `window/size/window_height_override=720` — initial window height (2× base)
  - `window/stretch/aspect="keep"` — preserve 16:9, letterbox on other shapes
  - `window/stretch/scale_mode="integer"` — whole-number upscaling, crisp pixels

### `boomer-shooter-game/scripts/autoload/display_manager.gd` (new)

Autoload singleton. On `_ready()`, sets fullscreen if `not OS.is_debug_build()`.
Exposes `set_fullscreen(enabled: bool) -> void` for a future settings menu.

## Verification

1. **Editor Play** → window opens at 1280×720, windowed, scene fills it crisply.
2. **Resize test** → drag window to non-16:9 shape; image stays 16:9 with
   uniform borders, no distortion.
3. **Release export** → opens fullscreen; on 1080p display no black bars
   (640×360 × 3 = 1920×1080 exactly).
