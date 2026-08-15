# Plan: Door Texture — First Authored 3D-Surface Art

- **Status:** Implemented
- **Date:** 2026-08-14
- **Deliverable:** `docs/tutorials/draw-door-texture-in-aseprite.html` plus material wiring
  on `scenes/levels/level_01.tscn`'s `Door/DoorMesh`
- **Implements:** the resolution budget and import rules of
  [ADR-0028](../adr/0028-pixel-art-content-standards.md). No new ADR — see
  [Why no ADR](#why-no-adr).

## Context

Every asset so far (spell icons, wand) is 2D screen-space art. `Door/DoorMesh` in
`scenes/levels/level_01.tscn` is a `CSGBox3D`, size `(2, 3, 0.3)`, with an inline
`StandardMaterial3D` (`albedo_color = Color(0.4, 0.267, 0.133)`, flat brown, no texture).
This is the first texture that has to sit on a 3D surface, which puts ADR-0028's 3D rules
(mipmaps on, Nearest-with-Mipmaps filtering, the `detect_3d` trap) into play for real for
the first time.

`scripts/door.gd` opens the door by setting `door_mesh.visible = false` — no slide, no
rotation. One static frame is all the door ever needs.

## The finding that shapes this plan: CSGBox3D does not tile

The open question going in was whether Godot generates CSG UVs in world units (so a 2m×3m
face would tile a texture 2×/3× unless compensated via `uv1_scale`). This was checked
empirically rather than assumed, with a headless probe script instantiating a
`CSGBox3D(size=(2,3,0.3))` and reading back `surface_get_arrays()`:

```
=== face normal (0, 0, 1) — front — (6 verts) ===   uv range: (0,0) to (1,1)
=== face normal (0, 0,-1) — back  — (6 verts) ===   uv range: (0,0) to (1,1)
=== face normal (1, 0, 0)         — (6 verts) ===   uv range: (0,0) to (1,1)
=== face normal (-1,0, 0)         — (6 verts) ===   uv range: (0,0) to (1,1)
=== face normal (0, 1, 0)         — (6 verts) ===   uv range: (0,0) to (1,1)
=== face normal (0,-1, 0)         — (6 verts) ===   uv range: (0,0) to (1,1)
```

**Every face of a `CSGBox3D` gets UVs normalized to `(0,0)`–`(1,1)`, independent of that
face's physical size.** This overturns the assumed risk: the door will not repeat. But it
means the texture always **stretches to exactly fill whatever aspect ratio the face has**
— so getting the canvas aspect ratio right is still the whole ballgame, just for
distortion rather than tiling. Default `uv1_scale = (1,1,1)` is correct and needs no
per-instance tuning.

**Consequence worth flagging, not fixing:** `CSGBox3D.material` is one material for all
six faces. The same 64×96 door art will also stretch onto the door's thin edge faces
(2m×0.3m top/bottom, 3m×0.3m sides) at the wrong aspect ratio. Those faces are only
visible edge-on, standing inside the door frame — an acceptable MVP tradeoff, not a defect
to engineer around now.

**Forward-looking note, filed for the wall/floor/ceiling pass, not acted on here:** since
CSG never tiles on its own, upcoming tileable surfaces will need `uv1_scale` set explicitly
(`face_size_in_metres / texture_size_in_metres`) to repeat a 64×64 tile across a larger
wall. The door needs none of this because it's a single non-repeating prop face.

## Decisions

### 1. Canvas: 64×96, matching the door's 2:3 aspect ratio exactly

ADR-0028 fixes 32 texels/m for world surfaces. Applied to the door's 2m×3m face:
**64×96 px**. The ADR's resolution table only lists 64×64 for wall/floor/ceiling *tiles*
and says nothing about props — 64×96 is the existing density rule applied to a
non-square face, not a new number needing a new ADR entry.

64:96 reduces to 2:3, exactly the door's physical aspect ratio, so — per the UV finding
above — the art maps onto the front/back faces with **no stretch distortion** at default
`uv1_scale`.

### 2. Content: a Hexen-style iron-banded wooden door, single static frame

Plain planks, matching the wand's rustic-wood material language, with a couple of
horizontal iron reinforcement bands and studs for a dungeon-door read — not a smooth
modern door. One frame only: `door.gd` hides the whole mesh on open, so there's no ajar
or swinging state to draw.

**Forward-compatible with a future slide/rotate-open animation.** If `door.gd` later
animates the door open (sliding or swinging) instead of toggling `visible`, this same
texture stays valid with no redraw. The precedent is already in this codebase: the wand
viewmodel's bob/recoil/switch-drop are all pure `position`/rotation changes over one
static texture (ADR-0022), never new drawn frames. A door open animation would work the
same way — the mesh's *transform* moves, the *texture* doesn't change — and a face's
local UV mapping (per the finding above) comes from the box's local `size`, not its
world transform, so translating or rotating the node in space doesn't touch the UVs at
all. New art would only be needed if a future design wants a visibly different *open*
appearance (e.g. a shattered or ajar look), which is a content decision for that future
task, not something this plan needs to hedge against now.

### 3. Location: `assets/textures/props/` — confirmed

The two existing asset folders (`assets/ui/viewmodel/`, `assets/ui/spell_icons/`) are both
2D/HUD. This is the first **3D-surface** texture, so it gets its own subtree:
`assets/textures/props/door.aseprite` → `door.png`. Reserves `assets/textures/` as the
home for the wall/floor/ceiling tiles that come next. Good enough as-is; can be
renamed/reorganized later if the wall/floor pass wants a different split.

### 4. Import settings — the 3D rules bite for real here

- `compress/mode = 0` (Lossless) — same as every asset so far.
- `mipmaps/generate = true` — **opposite of the HUD assets.** 3D surfaces need mipmaps to
  stop shimmering at distance; HUD/viewmodel textures must not have them.
- `detect_3d/compress_to = 0` set explicitly. Left at its default `1`, Godot silently
  re-imports the texture to lossy VRAM compression the instant it touches a 3D node
  (`icon.svg` is the live proof of this trap in the repo already). Verified by grepping
  the `.import` file after import, not by trusting the Import dock.
- `BaseMaterial3D.texture_filter = Nearest, with Mipmaps` on the door's material —
  editor-only property, see hand-off below.

### 5. Palette: DawnBringer 32, existing file

`assets/palettes/dawnbringer_32.gpl`, already committed. Same discipline as every asset so
far — every colour used must be a real DB32 entry.

## Material wiring is editor hand-off, not a text edit

`Door/DoorMesh`'s material is an inline `StandardMaterial3D` sub-resource in
`level_01.tscn`. Per `CLAUDE.md`'s division of labor, materials are visual tuning the
human owns in the 3D editor, even though the `.tscn` is technically text — same reasoning
as the wand's texture assignment being a hand-off rather than a direct property edit. The
committed tutorial carries the exact steps: select `Door/DoorMesh`, open its Material,
assign the new PNG as Albedo → Texture, reset Albedo Color to white so it stops tinting,
and set Texture Filter to Nearest Mipmap.

## No code or test changes

`door.gd` doesn't change — it already toggles `visible`/`use_collision` without touching
the material. There's no new logic to assert; this plan adds art and a material texture
reference, nothing GDScript-testable. Full suite re-run after the editor hand-off is a
regression check, not new coverage. Baseline: **232/232 passing.**

## Order of work

1. This plan → presented via lavish → approved
2. `docs/tutorials/draw-door-texture-in-aseprite.html` → presented via lavish → drawing
   begins. Follows the spell-icon/wand precedent: numbered steps, trap callouts, ASCII
   placement grid.
3. Art: `assets/textures/props/door.aseprite` (single layer) → exported `door.png`
4. Import verification: grep the `.import` for `compress/mode=0`,
   `detect_3d/compress_to=0`, `mipmaps/generate=true`
5. Editor hand-off: assign the texture and filter mode on `Door/DoorMesh`'s material in
   `scenes/levels/level_01.tscn`, save
6. Full suite run to confirm no regression; legibility pass

Roughly 6 files (`.aseprite`, `.png`, `.import`, this plan, the tutorial,
`docs/tooling/pixel-art-tooling.md`) plus the human-driven `.tscn` diff — comfortably
under the 12-file limit.

## Deliberately out of scope

- **Seamless tiling.** The door is a single non-repeating prop face; Aseprite's Tiled Mode
  isn't needed here. Wall/floor/ceiling textures are the next task and do need it.
- **`debug_platforming.tscn`'s door.** It's an `8×3×0.3` box — a different aspect ratio —
  used only in a debug/jump-test scene. Retexturing it isn't part of this task; flagging
  so it isn't mistaken for an oversight.
- **The Aseprite Wizard addon (ADR-0027).** Still not installed; one static frame imports
  natively. Still deferred to the enemy billboard.
- **An open/ajar frame or animation.** `door.gd` hides the whole mesh; there's nothing to
  animate.
- **Swapping `CSGBox3D` for a `MeshInstance3D` + `BoxMesh`.** The UV finding above removes
  the reason to consider this — CSG's per-face 0–1 UVs work fine for a single prop face.

## Why no ADR

Nothing here diverges from ADR-0028 — the resolution budget, palette rule and import
settings all apply unchanged, just extended (mechanically, not by new judgment) to a
non-square prop face. The CSGBox3D UV behavior is an engine fact discovered along the way,
not an architectural choice; it doesn't change how future authored art gets imported or
organized. It's documented in this plan and, so the finding isn't re-derived from scratch
for the next 3D-surface asset, folded into
[`docs/tooling/pixel-art-tooling.md`](../tooling/pixel-art-tooling.md)'s
Godot-integration gotchas list as part of this same change (gotcha 5).
