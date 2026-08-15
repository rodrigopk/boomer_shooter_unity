# Plan: Wall Texture — First Tileable 3D-Surface Art

- **Status:** Implemented
- **Date:** 2026-08-15
- **Deliverable:** `assets/textures/walls/wall_stone.aseprite` → `wall_stone.png` (64×64,
  single layer) plus `docs/tutorials/draw-wall-texture-in-aseprite.html` and material
  wiring across all 12 wall `CSGBox3D` nodes in `scenes/levels/level_01.tscn`
- **Implements:** the resolution budget and import rules of
  [ADR-0028](../adr/0028-pixel-art-content-standards.md), extending gotcha 5 in
  [`pixel-art-tooling.md`](../tooling/pixel-art-tooling.md) with a second finding (below).
  No new ADR — see [Why no ADR](#why-no-adr).

## Context

The door (`c80cb0e`) was the first drawn 3D-surface texture, but it's a single
non-repeating face — `CSGBox3D` UVs are always `(0,0)`–`(1,1)` per face (gotcha 5), which
happened to mean the door art just stretches to fit, no tiling involved. Walls are the
first surface that actually needs to **repeat**: same 64×64 stone tile, applied across 12
wall nodes of varying length.

All 12 walls (`StartWallSouth`, `StartWallEast`, `StartWallWest`, `StartWallNorthEast`,
`StartWallNorthWest`, `CorridorWallEast`, `CorridorWallWest`, `SwitchWallNorth`,
`SwitchWallEast`, `SwitchWallWest`, `SwitchWallSouthEast`, `SwitchWallSouthWest`) are direct
children of the level root and currently have **no material at all** — not even a flat
color, unlike the door before its texture landed.

Floor and ceiling are **explicitly out of scope** for this pass — deferred to a follow-up,
where they'll share one texture between them (already decided). A second "cracked/mossy"
wall variant is also deferred: this pass is **one tile, applied everywhere**, matching
Week 3–4 scope discipline (assemble-and-tune, not new asset variety).

## The findings that shape this plan

Both were checked empirically with headless Godot probes, not assumed:

**1. These walls get their world size from transform *scale*, not the `size` property**
(unlike the door, which used `size` directly). This turns out not to change the UV
mechanism: `surface_get_arrays()` still returns the box's unscaled local vertices (`-0.5`
to `0.5`), and UVs are still exactly `(0,0)`–`(1,1)` per face regardless of the applied
scale. So `uv1_scale` per node is still the only way to tile — same mechanism as gotcha 5,
just confirmed under a second box setup.

**2. `uv1_scale.x` and `uv1_scale.y` do not consistently mean "width" and "height" across
differently-oriented walls.** This is the trap most likely to bite. Probing a scaled box
`(20, 5, 0.5)` and reading back UV-to-local-position correlation per face:

- On a **Z-normal face** (wall runs along X, thin along Z — e.g. `StartWallSouth`):
  `UV.x` follows local **X** (the wall's width), `UV.y` follows local **Y** (height).
- On an **X-normal face** (wall runs along Z, thin along X — e.g. `StartWallEast`):
  `UV.x` follows local **Y** (height!), `UV.y` follows local **Z** (the wall's width).

U and V are **swapped between the two wall orientations.** Applying `(width/2, 2.5, 1)`
uniformly to every wall would silently double the texel density on half of them and halve
it on the other half — the "one wall crisp, one wall mushy" failure ADR-0028 calls out as
the most common amateur-retro-FPS tell. It wouldn't look obviously *broken*, just
inconsistent, which is what makes it worth flagging explicitly rather than trusting a
single formula.

**Also confirmed, both good news:** `StandardMaterial3D.texture_repeat` defaults to `true`
(so `uv1_scale > 1` tiles with no extra setting), and `texture_filter` defaults to `3`
(Linear Mipmap) — confirming the same override to `2` (Nearest Mipmap) the door needed is
required here too, for the same reason (hard pixel edges, not smoothed).

## Decisions

### 1. Canvas: 64×64, per ADR-0028's existing wall/floor/ceiling budget

No new derivation needed — walls are always square tiles at the ADR's fixed 32 texels/m.

### 2. Content: one seamless Hexen-style dungeon stone tile

Plain worn stone blockwork, same desaturated-earth palette language as the door, drawn in
**Aseprite's Tiled Mode** (`View → Tiled Mode → Both Axes`) so seams are caught live while
drawing — the door didn't need this since it was a single non-repeating face; this is the
first asset that does.

### 3. Location: `assets/textures/walls/wall_stone.aseprite` — confirmed

Sibling to the door's `assets/textures/props/`, per that plan's forward note reserving
`assets/textures/` for the wall/floor/ceiling tiles.

### 4. `uv1_scale` per node — only 4 distinct setups needed, not 12

All walls are a uniform **5m tall, 0.5m thick**. Height always contributes a `2.5` factor
(5m ÷ 2m-per-tile). 5m isn't a whole multiple of 2m, so the tile repeats 2.5× vertically —
expected and fine for a genuinely seamless tile, not a sign something's off. Only 4 widths
exist across all 12 walls:

| Orientation | Width | `uv1_scale` | Nodes |
|---|---|---|---|
| Z-normal (runs along X) | 20m | `(10, 2.5, 1)` | `StartWallSouth`, `SwitchWallNorth` |
| Z-normal (runs along X) | 7m | `(3.5, 2.5, 1)` | `StartWallNorthEast`, `StartWallNorthWest`, `SwitchWallSouthEast`, `SwitchWallSouthWest` |
| X-normal (runs along Z) | 12m | `(2.5, 6, 1)` | `StartWallEast`, `StartWallWest`, `SwitchWallEast`, `SwitchWallWest` |
| X-normal (runs along Z) | 8m | `(2.5, 4, 1)` | `CorridorWallEast`, `CorridorWallWest` |

Note the X-normal rows carry the **swapped** factor first (height-driven `2.5`/`1` in the
`x` slot per finding 2 above) — set up one wall per row in the editor, then copy/paste that
material onto its row siblings; no per-node re-derivation needed.

### 5. Import settings — same 3D rules as the door

- `compress/mode = 0` (Lossless).
- `mipmaps/generate = true` (3D surface).
- `detect_3d/compress_to = 0` set explicitly (Godot silently re-imports to lossy VRAM
  compression on 3D touch otherwise).
- `BaseMaterial3D.texture_filter = Nearest, with Mipmaps` on every wall material —
  editor-only property, see hand-off below.
- `texture_repeat` — leave at its default `true`; no override needed.

### 6. Palette: DawnBringer 32, existing file

Same discipline as every asset so far: `assets/palettes/dawnbringer_32.gpl`.

## Resolved during review

- **File location** — `assets/textures/walls/wall_stone.aseprite` confirmed.
- **Fold finding 2 (the U/V axis swap) into `pixel-art-tooling.md`** — confirmed. Added as
  gotcha 6 as part of this same change, same treatment as gotcha 5 for the door's CSG-UV
  finding.

## Material wiring is editor hand-off, not a text edit

Same reasoning as the door: materials are visual tuning the human owns in the 3D editor,
even though the `.tscn` is technically text. The committed tutorial will cover: create one
`StandardMaterial3D` per row in the table above (4 total), assign `wall_stone.png` as
Albedo → Texture, reset Albedo Color to white, set Texture Filter to Nearest Mipmap and
`uv1_scale` per the table, then copy/paste each material onto its row's remaining nodes.

## No code or test changes

No script currently touches these walls' materials — this is art plus material references
only, nothing GDScript-testable. Full suite re-run after the editor hand-off is a
regression check. Baseline: **232/232 passing.**

## Order of work

1. This plan → presented via lavish → approved
2. Fold finding 2 into `pixel-art-tooling.md` as gotcha 6 (done as part of this same change)
3. `docs/tutorials/draw-wall-texture-in-aseprite.html` → presented via lavish → drawing
   begins. Follows the door/spell-icon precedent: numbered steps, trap callouts, a tiled
   preview callout for the seam check.
4. Art: `assets/textures/walls/wall_stone.aseprite` (single layer, Tiled Mode) → exported
   `wall_stone.png`
5. Import verification: grep the `.import` for `compress/mode=0`,
   `detect_3d/compress_to=0`, `mipmaps/generate=true`
6. Editor hand-off: create the 4 materials, set `uv1_scale`/texture/filter per the table,
   assign across all 12 wall nodes in `scenes/levels/level_01.tscn`, save
7. Full suite run to confirm no regression; legibility pass

Roughly 6 files (`.aseprite`, `.png`, `.import`, this plan, the tutorial, optionally
`pixel-art-tooling.md`) plus the human-driven `.tscn` diff — comfortably under the 12-file
limit.

## Deliberately out of scope

- **Floor and ceiling textures.** Different plan, different texture-sharing decision
  already made; not touched here.
- **A second "cracked/mossy" wall variant.** One tile, applied everywhere, this pass.
- **`debug_platforming.tscn`.** Same reasoning as the door plan: a debug/jump-test scene,
  not part of the real level.
- **The Aseprite Wizard addon (ADR-0027).** Still not installed; one static tile imports
  natively.
- **Swapping `CSGBox3D` for `MeshInstance3D` + `BoxMesh`.** `uv1_scale` solves tiling
  cleanly; no reason to change the node type.

## Why no ADR

Nothing here diverges from ADR-0028 — the resolution budget, palette rule, texel density
and import settings all apply unchanged. The UV-axis-swap is an engine fact discovered
along the way, not an architectural choice, same reasoning as gotcha 5 for the door.
