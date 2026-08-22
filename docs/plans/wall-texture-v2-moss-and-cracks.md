# Plan: Wall Texture v2 — Cobblestone, Moss & Weathering

- **Status:** Implemented
- **Date:** 2026-08-19
- **Deliverable:** revised `assets/textures/walls/wall_stone.aseprite` → `wall_stone.png`
  (same 64×64, single layer, **same file path**) plus
  `docs/tutorials/draw-wall-texture-v2-cobblestone-and-moss-in-aseprite.html`. **No
  `.tscn` changes.**
- **Implements:** the resolution budget and palette rule of
  [ADR-0028](../adr/0028-pixel-art-content-standards.md), unchanged. No new ADR — see
  [Why no ADR](#why-no-adr).

## Context

Wall texture v1 (`34a7d30`) landed, technically matching the flat lit/mid/shadow banding
spec and tiling cleanly, but after playing with it wired in, the read is "more like
concrete blocks than stone bricks" — too uniform/smooth. The first pass at a v2 plan
scoped this as "keep v1's running-bond brick blocks, add moss and hairline cracks on
top" — but after seeing a reference image (a mossy-cobblestone look, irregular stones
rather than a rectangular brick grid, with soft diffuse moss and no distinct crack
strokes), that scope changed:

- **Base stone shape changes too** — irregular cobblestone, not the rectangular
  running-bond blocks from v1. This is a redraw of the tile's content, not an additive
  pass on top of it.
- **No distinct crack strokes.** The reference's weathered look comes from per-stone
  tonal mottling, not drawn hairlines — dropped in favor of that technique.
- **Moss reads as soft, diffuse patches** spreading across several stones and gaps,
  rather than clumps confined to mortar joints.

**Scoping assumption, still holds:** all 12 wall `CSGBox3D` nodes already point at
`assets/textures/walls/wall_stone.png` through the same 4 shared `StandardMaterial3D`s
from v1 (grouped by `uv1_scale`, per gotcha 6 in `pixel-art-tooling.md`). The geometry and
`uv1_scale` values haven't changed, and this pass still doesn't change the canvas size or
file path — only what's drawn on it. So this is still **edit the same
`wall_stone.aseprite` source in place, re-export over the same `wall_stone.png` path,
zero `.tscn` edits.** What changed is the content decision below, not the wiring story.

**Assumption still holds:** this revises the *one* shared tile everyone already uses,
not a second alternating tile for wall-to-wall variety (confirmed in the first plan
review, unaffected by the cobblestone pivot).

## Decisions

### 1. Canvas: unchanged — 64×64, single layer

Still no new derivation needed — same resolution budget, same file, same layer count.
Unlike the first v2 scoping, this pass **redraws the tile's content wholesale** rather
than adding detail on top of v1's pattern, but the canvas itself doesn't change.

### 2. Content — irregular cobblestone, mottled shading, diffuse moss

- **Stone shapes:** irregular polygonal stones, roughly 10–16px across (comparable
  footprint to v1's 16px blocks, but organic outlines instead of a rectangular
  running-bond grid). Thin (1–2px) dark gap lines between stones, using the same mortar
  tone (`#222034`) — thinner than v1's 4px joints, since cobblestone gaps read as cracks
  between irregular rocks, not mortared brick seams.
- **Per-stone mottled shading, not banded regions:** within each stone, dither/mix the
  existing grey ramp (`#847e87` lit, `#595652` mid, `#323c39` shadow, `#696a6a` fleck)
  rather than laying them out as clean horizontal bands. This mottling is what supplies
  the "cracked/weathered" read — **no separate crack strokes this pass.**
- **Moss:** soft, diffuse patches using DawnBringer 32's existing greens (`#4B692F` main,
  `#6ABE30` sparse highlight, same as before) — but scattered/stippled at the edges
  instead of solid-filled clumps, and spanning across several stones and the gaps between
  them rather than sitting inside one joint.

### 3. Tiling discipline — Tiled Mode ON while drawing, a deliberate exception

Every prior tutorial in this project (door, wall v1, wand) left Tiled Mode **off** while
drawing, because those canvases start **transparent**, and a live tiled preview makes the
actual canvas edges hard to see against the repeated copies. That reasoning doesn't apply
here: this tile is **opaque stone color from the first stroke**, and the content is
organic rather than grid-exact, so there's real value in seeing the wraparound live while
placing stones near a border — the standard technique for hand-drawing seamless organic
textures. **Turn on `View → Tiled Mode → Both Axes` from Part 0 this time**, not just for
an end-of-drawing check. Flagging this explicitly since it reverses established guidance
— it's not a lapse, it's specific to this tile's opaque, non-grid content.

### 4. Review process — same as before

Pixel-level Python/Pillow check (exact colors used, seam closure at tile boundaries, no
accidental duplicate regions) before treating a draft as final, not eyeballing a
screenshot alone.

### 5. Import settings — unchanged, nothing to re-set

Same file path means the existing `wall_stone.png.import` (compress/mode=0,
mipmaps/generate=true, detect_3d/compress_to=0) and the 4 materials' Nearest-Mipmap filter
apply automatically on re-import. Nothing to touch.

### 6. Palette — same file, no new colors

`assets/palettes/dawnbringer_32.gpl` already has the greys and greens this needs.

## Wiring — none needed this time

Unlike v1 (4 new materials wired across 12 nodes), there is no editor hand-off beyond
letting Godot re-import the overwritten PNG on next editor focus.

## No code or test changes

Pure art change — no script touches wall materials. Full GUT suite re-run after re-import
as a regression sanity check anyway. Baseline: **232/232 passing.**

## Order of work

1. This plan → presented via lavish → approved
2. `docs/tutorials/draw-wall-texture-v2-cobblestone-and-moss-in-aseprite.html` →
   presented via lavish → drawing begins
3. Edit `wall_stone.aseprite` in place (Tiled Mode on throughout, per Decision 3),
   re-export over `wall_stone.png`
4. Pixel-level review (Pillow) of the export before calling it final
5. Bring Godot into editor focus to trigger re-import; verify in-game (screenshot check)
   that walls read as mossy cobblestone
6. Full suite run to confirm no regression

4 files total (`.aseprite`, `.png`, this plan, the tutorial) — well under the 12-file
limit, and no `.tscn` diff at all.

## Deliberately out of scope

- **Distinct hairline crack strokes.** Superseded by per-stone mottling per Decision 2.
- **A second alternating tile / wall-to-wall variety.** This pass revises the one shared
  tile in place.
- **Floor and ceiling textures.** Still deferred; unrelated decision already made.
- **Re-deriving `uv1_scale` or touching `level_01.tscn`.** Geometry unchanged, not needed.
- **`debug_platforming.tscn`.** Still out of scope, same reasoning as v1.

## Why no ADR

Nothing here changes the rendering approach, resolution budget, or palette rule from
ADR-0028 — this is a different drawing style for one texture asset, not a new engine
mechanism or cross-system pattern, same reasoning v1 used for its own no-ADR call.
