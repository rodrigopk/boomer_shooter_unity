# Plan: Floor & Ceiling Texture — Worn Stone Flagstones

- **Status:** Implemented
- **Date:** 2026-08-22
- **Deliverable:** `assets/textures/floors/floor_stone.aseprite` → `floor_stone.png`
  (64×64, single layer) plus `docs/tutorials/draw-floor-texture-in-aseprite.html` and
  material wiring across all 6 floor/ceiling `CSGBox3D` nodes in
  `scenes/levels/level_01.tscn` (2 shared `StandardMaterial3D`s).
- **Implements:** the resolution budget and import rules of
  [ADR-0028](../adr/0028-pixel-art-content-standards.md), extending
  [`pixel-art-tooling.md`](../tooling/pixel-art-tooling.md) with gotcha 7 (below). No new
  ADR — see [Why no ADR](#why-no-adr).

## Context

Floor and ceiling were explicitly deferred in both wall passes — "will share one texture
between them" was already decided, but never scoped. All 6 nodes
(`StartFloor`, `StartCeiling`, `CorridorFloor`, `CorridorCeiling`, `SwitchFloor`,
`SwitchCeiling`) are direct children of the level root and currently have **no material
at all**, same starting point the walls had before v1.

The ask: **worn stone tiles, with some cracks, in the same palette as the cobblestone
walls, no moss.** Two things distinguish this from the wall v2 pass:

- **Explicit crack strokes are wanted here** — the opposite call from wall v2, which
  dropped cracks in favor of mottling alone. Floors get both: mottled shading for general
  wear, plus a couple of visible crack lines.
- **No moss.** Skip the green palette entries entirely; reuse only the grey stone ramp
  and mortar tone the walls already established, for a cohesive dungeon material set.

## The finding that shapes this plan

Checked empirically with a headless Godot probe (`surface_get_arrays()` on a scaled
`(20, 0.5, 12)` box — `StartFloor`'s real footprint), not assumed:

**A Y-normal face maps `uv1_scale` to a third axis combination, matching neither wall
orientation.** On the floor's **top** face (normal `+Y`), `UV.x` follows local **Z**
and `UV.y` follows local **X** — the opposite pairing from a Z-normal wall, where `UV.x`
follows width (X). The ceiling's **bottom** face (normal `-Y`) follows the same X/Z
pairing, just V-mirrored — the physical tiling density is identical, so **a floor and its
matching ceiling can share one material.** Full detail and the raw probe output are now
gotcha 7 in `pixel-art-tooling.md`.

Practical consequence — for a floor/ceiling tile, `uv1_scale.x` is derived from the room's
**Z-depth**, `uv1_scale.y` from its **X-width** (2m per tile repeat, same as walls):

| Footprint | Nodes | World size (X×Z) | `uv1_scale` |
|---|---|---|---|
| A | `StartFloor`, `StartCeiling`, `SwitchFloor`, `SwitchCeiling` | 20m × 12m | `(6, 10, 1)` |
| B | `CorridorFloor`, `CorridorCeiling` | 6m × 8m | `(4, 3, 1)` |

Only **2 shared materials** needed for all 6 nodes — better economy than walls' 4-for-12,
because floor and ceiling of the same room are identical footprints and can literally
share one material resource (same texture, same `uv1_scale`, same filter).

## Decisions

### 1. Canvas: 64×64, single layer — same ADR-0028 budget, no new derivation

Floor/ceiling tiles are square at the fixed 32 texels/m, same rule walls already used.

### 2. Content: worn flagstone slabs, not wall cobblestone

- **Shape:** larger, more rectangular-ish stone slabs than the wall's small pebble-like
  cobbles — flagstone paving reads differently underfoot than a cobblestone wall, and the
  size contrast helps floor and wall stay visually distinct even sharing a palette. Aim
  for roughly 3–4 slabs across the 64px tile (~16–24px each), with a thin, slightly
  irregular grout line between them (not a perfectly straight brick grid — worn flagstone
  settles unevenly).
- **Shading:** same per-stone mottling technique as the walls (dither the grey ramp
  within each slab rather than clean bands) for general wear.
- **Cracks:** unlike the walls, add 2–3 explicit hairline crack strokes crossing one or
  two slabs each, non-straight — the visible-damage detail the walls deliberately
  dropped.
- **No moss.** Skip `#4B692F`/`#6ABE30` entirely this pass.

### 3. Palette: reuse the walls' grey ramp, no new colors

`#847e87` lit, `#595652` mid, `#323c39` shadow, `#696a6a` fleck, `#222034` mortar/gap —
the exact set wall v2 already established. Same `assets/palettes/dawnbringer_32.gpl`
file. Nothing new to add, which is what makes floor and wall read as the same dungeon
material.

### 4. Tiling discipline: Tiled Mode on throughout, same exception as wall v2

This is a full from-scratch draw on an opaque canvas (not additive detail on a
transparent one), so the same reasoning wall v2 used applies: turn on
`View → Tiled Mode → Both Axes` from Part 0 and leave it on, rather than the
transparent-canvas-era "off until the final check" convention.

### 5. Review process — same as both wall passes

Pixel-level Python/Pillow check (exact colors used, seam closure, no accidental
duplicate regions) before treating a draft as final.

### 6. Import settings — same 3D rules as the walls

- `compress/mode = 0` (Lossless).
- `mipmaps/generate = true` (3D surface).
- `detect_3d/compress_to = 0` set explicitly.
- `BaseMaterial3D.texture_filter = Nearest, with Mipmaps` on both materials.
- `texture_repeat` — leave at its default `true`.

### 7. Location: `assets/textures/floors/floor_stone.aseprite` — new sibling folder

Sibling to `assets/textures/walls/`, per the wall v1 plan's forward note reserving
`assets/textures/` for wall/floor/ceiling tiles, one subfolder per surface type.

## Material wiring is editor hand-off, not a text edit

Same reasoning as every prior texture pass: materials are visual tuning the human owns in
the 3D editor, even though the `.tscn` is technically text. The tutorial will cover:
create 2 `StandardMaterial3D`s (one per footprint in the table above), assign
`floor_stone.png` as Albedo → Texture, reset Albedo Color to white, set Texture Filter to
Nearest Mipmap and `uv1_scale` per the table, then assign each material to **both** the
floor and ceiling node of its footprint (4 nodes for group A, 2 for group B) — no
copy/paste needed since it's the same resource assigned directly, not duplicated per
node.

## No code or test changes

No script touches floor/ceiling materials — this is art plus material references only.
Full suite re-run after the editor hand-off is a regression check. Baseline:
**232/232 passing.**

## Order of work

1. This plan → presented via lavish → approved
2. `docs/tutorials/draw-floor-texture-in-aseprite.html` → presented via lavish → drawing
   begins (Tiled Mode on throughout, per Decision 4)
3. Art: `assets/textures/floors/floor_stone.aseprite` (single layer) → exported
   `floor_stone.png`
4. Pixel-level review (Pillow) of the export
5. Import verification: grep the `.import` for `compress/mode=0`,
   `detect_3d/compress_to=0`, `mipmaps/generate=true`
6. Editor hand-off: create the 2 materials, set `uv1_scale`/texture/filter per the table,
   assign across all 6 floor/ceiling nodes in `scenes/levels/level_01.tscn`, save
7. Full suite run to confirm no regression; in-game screenshot verification

Roughly 5 files (`.aseprite`, `.png`, `.import`, this plan, the tutorial) plus the
human-driven `.tscn` diff — comfortably under the 12-file limit.

## Deliberately out of scope

- **Moss.** Explicitly excluded this pass per the ask — floors read as dry, cracked
  stone; walls keep the moss.
- **A second alternating floor tile.** One tile, applied to both floor and ceiling
  everywhere, same discipline as every prior surface pass.
- **`debug_platforming.tscn`.** Debug/jump-test scene, not part of the real level, same
  reasoning as every prior pass.
- **Re-touching wall materials.** Walls are done; this pass only adds floor/ceiling.

## Why no ADR

Nothing here diverges from ADR-0028 — the resolution budget, palette rule, texel density
and import settings all apply unchanged. The Y-normal UV mapping is an engine fact
discovered along the way (now gotcha 7), not an architectural choice, same reasoning both
wall passes used.
