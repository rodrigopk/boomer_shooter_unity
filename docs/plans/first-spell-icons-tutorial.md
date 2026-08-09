# Plan: First Pixel Art Asset — Spell Icons Tutorial

- **Status:** Implemented
- **Date:** 2026-08-07
- **Deliverable:** [`../tutorials/draw-spell-icons-in-aseprite.html`](../tutorials/draw-spell-icons-in-aseprite.html)

## Context

The project had zero authored art — enemies point at `icon.svg`, the wand viewmodel is
drawn with `_draw()` ([ADR-0022](../adr/0022-weapon-viewmodel-procedural-2d-overlay.md)),
and the HUD spell indicator falls back to a flat colour square. Aseprite is purchased and
[ADR-0027](../adr/0027-aseprite-as-art-source-and-importer.md) /
[ADR-0028](../adr/0028-pixel-art-content-standards.md) are drafted but unimplemented: no
palette committed, no `assets/` directory, nothing through the pipeline end to end.

This tutorial stands the pipeline up using the smallest real asset available.

**Why spell icons, not the wand.** `SpellData.icon` already exists
(`scripts/data/spell_data.gd:11`) and `hud.gd:89` `icon_for()` already consumes it,
falling back to a generated 16×16 colour swatch when null. The asset needs **zero code
changes**. The wand would require `weapon_view.gd` surgery to keep the tip glow, muzzle
flash and fizzle smoke procedural while swapping the shaft for a texture — a worse first
step.

## Key decision: 24×24, not 32×32

The `SpellIcon` `TextureRect` in `scenes/ui/HUD.tscn` is **48×48**
(`offset_left=480, offset_right=528, offset_top=8, offset_bottom=56`), and
`TextureRect`'s default `stretch_mode = STRETCH_SCALE` scales the texture to fill it.
Only integer divisors of 48 stay pixel-perfect:

| Source | Scale | Verdict |
|---|---|---|
| 48×48 | 1× | Pixel-perfect, but fine-grained — reads less like pixel art |
| **24×24** | **2×** | **Pixel-perfect and chunky. Chosen.** |
| 16×16 | 3× | Pixel-perfect, matches the existing fallback, tight to draw |
| 32×32 | 1.5× | Breaks the pixel grid — uneven pixel sizes |

The 1.5× trap is called out in the tutorial as a teaching moment, since rounding up to 32
is the natural instinct.

## Tutorial structure

| Part | Covers |
|---|---|
| 0 | Create `assets/palettes/` + `assets/ui/spell_icons/`; load DB32; save `dawnbringer_32.gpl` into the repo (implements ADR-0028's palette rule) |
| 1 | Draw firebolt, guided — canvas setup, 5-step value ramp, silhouette → fill → core → outline, export |
| 2 | Draw ice_cone and lightning with less hand-holding; separate them by **shape**, since both are blue |
| 3 | Import; verify `Compress → Mode = Lossless` on each PNG |
| 4 | Assign to the three `.tres` files; run; verify against `logs/game.log`; confirm 2× scaling; run tests |

## Facts verified while authoring

Everything asserted in the tutorial was checked against the local install rather than
assumed:

- **Aseprite 1.3.18.1-arm64** — native Apple Silicon, confirming ADR-0027's platform claim.
- **DB32 ships bundled** at
  `/Applications/Aseprite.app/Contents/Resources/data/extensions/dawnbringer-palettes/db32.gpl`
  (extension id `DB32`). Nothing to download; the tutorial gives both the presets popup and
  this path as a fallback.
- **Exact UI strings** pulled from `Contents/Resources/data/strings/en.ini` — `New Sprite`
  fields, `Load Palette` vs `Save Palette` vs `Save Palette as Preset`, `Export As…` /
  `Export File`, `View → Show → Pixel Grid`.
- **Palette hex values** read from the bundled `.gpl`, so the ramps name real DB32 entries.
- **`draw_wand` is bound to R**; the bag rolls a random wand behind a 30s cooldown
  (`bag_of_holding.gd`), which is why the tutorial gives the temporary-cooldown-zero route.
- **`icon.svg.import` has `compress/mode=2` / `"vram_texture": true`** — Godot's Detect 3D
  converted it when `enemy.tscn` used it on a `Sprite3D`. Used in the tutorial as concrete
  evidence for ADR-0028's compression rule.

## Deliberately out of scope

- **The Aseprite Wizard addon (ADR-0027) is not installed.** It converts animation tags to
  `SpriteFrames`; a static single-frame PNG imports natively. Deferred to the first
  animated asset (the enemy billboard). ADR-0027 therefore remains unimplemented after
  this tutorial; ADR-0028 becomes partially implemented — palette and import settings are
  exercised, resolution budget and texel density are not, since no world textures are
  involved.
- The wand viewmodel PNG swap — needs a `weapon_view.gd` change, so it earns its own
  tutorial plus a code task.
- Adding `*.aseprite` to the export exclude filter. Harmless for dev builds; worth doing
  before any real export.

## Open item

ADR-0027 and ADR-0028 are still `Proposed`. This tutorial implements part of 0028.
