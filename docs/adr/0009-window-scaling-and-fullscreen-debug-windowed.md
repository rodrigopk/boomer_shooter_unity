# ADR-0009: Window scaling + fullscreen-release / windowed-debug

- **Status:** Accepted
- **Date:** 2026-06-06

## Context

The game renders at a low base resolution (`640×360`) to produce a retro, pixelated
look — this is the approach established in ADR-0003. However, the project never
configured the OS window to scale that viewport up to fill the display. The window
was opening at the native render size (`640×360`), which is far too small to play
on a modern Retina display.

Two distinct requirements pulled in different directions:

- **Release builds** should open **fullscreen**, filling the display with the
  upscaled viewport — the most immersive, authentic retro arcade feel.
- **Debug builds** (editor Play runs and debug exports) should stay **windowed**
  so developers can keep the Godot editor, terminal, and the game visible
  simultaneously without having to dismiss a fullscreen window on every iteration.

Additionally, a future settings menu will let the player toggle between fullscreen
and windowed at runtime, so the implementation needs a clearly-owned, globally-
accessible seam for that call.

## Decision

We will:

1. Configure `project.godot`'s `[display]` section to:
   - Open the initial window at **1280×720** (exactly 2× the 640×360 base),
     giving debug runs a comfortable default size.
   - Use `stretch/mode="viewport"` (already set) to render at the low base
     resolution and upscale to the window.
   - Use `stretch/aspect="keep"` to letterbox/pillarbox rather than distort the
     image on non-16:9 window shapes.
   - Use `stretch/scale_mode="integer"` so pixels are upscaled only by whole
     numbers, keeping them perfectly square and crisp with no shimmer.

2. Add a **`display_manager.gd` autoload singleton** at
   `res://scripts/autoload/display_manager.gd`, registered as `DisplayManager`
   in `project.godot`. On `_ready()` it checks `OS.is_debug_build()`: if this is
   a release build, it calls `DisplayServer.window_set_mode(WINDOW_MODE_FULLSCREEN)`;
   debug builds do nothing (the project setting's initial window size applies).
   The autoload also exposes `set_fullscreen(enabled: bool) -> void` as the
   public seam for a future settings menu.

## Alternatives considered

- **Export-preset override (Approach B)** — set fullscreen in `project.godot` and
  override to windowed in the export preset. Rejected because it is compile-time
  only, does not apply to editor Play runs, and would break runtime user preference
  toggling from a settings menu.
- **Logic in `main.tscn` root script (Approach C)** — same `OS.is_debug_build()`
  branch but placed in the main scene's `_ready()`. Rejected because it couples
  display setup to a scene; moving or reworking the scene would drag display logic
  with it, and a settings menu would need a scene reference rather than a global
  autoload call.

## Consequences

- The game window now fills the display at runtime (fullscreen in release builds),
  resolving the "tiny window" issue from Week 1.
- Integer scaling means the displayed image is always a whole-number multiple of
  the base resolution; on displays whose height is not a clean multiple of 360 (e.g.
  1440p = 4× with zero remainder, 1080p = 3×, 720p = 2×), there are no black bars.
  On unusual resolutions, a small uniform border may appear — an accepted downside
  of crisp pixels.
- `DisplayManager` is the single owner of window-mode state, ready to be extended
  with on-disk persistence and settings-menu wiring without architectural change.
- One additional autoload is registered, adding a negligible startup cost.

---

> **Status values:** `Proposed` · `Accepted` · `Rejected` ·
> `Superseded by ADR-XXXX` · `Deprecated`.
> Once an ADR is `Accepted`, its body is immutable — the only edit allowed is
> updating the Status line. To reverse a decision, write a new ADR.
