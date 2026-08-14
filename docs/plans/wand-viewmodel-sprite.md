# Plan: Wand Viewmodel — Procedural Shaft → Drawn Sprite

- **Status:** Implemented
- **Date:** 2026-08-09
- **Deliverable:** [`../tutorials/draw-wand-viewmodel-in-aseprite.html`](../tutorials/draw-wand-viewmodel-in-aseprite.html)
  plus a `weapon_view.gd` change
- **Implements:** the PNG swap [ADR-0022](../adr/0022-weapon-viewmodel-procedural-2d-overlay.md)
  designed for; the resolution budget and import rules of
  [ADR-0028](../adr/0028-pixel-art-content-standards.md)

## Context

The spell-icon tutorial stood the pixel-art pipeline up end to end — palette committed,
`assets/` created, three 24×24 PNGs imported and consumed. It deliberately skipped the
wand because the wand is the first asset that needs a **code change** to land.

`scenes/ui/weapon_view.gd` draws the whole viewmodel in `_draw()`: a dark shaft rectangle
plus a filled circle for the glowing tip, with a muzzle-flash bloom and fizzle smoke on
top. ADR-0022 chose that procedurally and said so explicitly:

> the procedural `Control` is a clean **drop-in for a PNG later** — the same
> node/anchor/animation wiring stands, only `_draw()` is swapped for a texture.

This plan takes that swap. **No new ADR** — the work lands inside ADR-0022's stated
design, and ADR-0028 already fixes palette, resolution and import settings.

## Decisions

Four choices were settled before writing this plan.

### 1. 96×96, right-handed, angled out of the lower-right

ADR-0028's resolution budget puts the viewmodel at "native 640×360 scale, never upscaled
from smaller" — i.e. **1×**. So the canvas size *is* the on-screen size, and the
non-integer-scaling trap that drove the icons to 24×24 cannot apply here.

96×96 is 15% of viewport width and 27% of its height, anchored bottom and right of centre
so the wand rises out of the lower-right corner. That is the genre-standard FPS viewmodel
read, and a real step up from today's ~18×73 vertical bar.

**The caster is right-handed:** the stick enters at the bottom-right of the canvas and
angles up and to the **left**, so the burnt tip ends up near the screen centre, below the
crosshair. Pointing it the other way would read as a left-handed caster and would throw
the glow out toward the screen edge, away from where the player is aiming.

### 2. Clean replace — no procedural fallback

The shaft-drawing code is deleted rather than kept as a `wand_body == null` fallback. One
drawing path, shorter file. The cost is an interim where the wand is missing from the
screen until the art lands, which is why the tutorial ships first (see *Order of work*).

### 3. A plain wooden stick with a burnt tip, on two textures

The wand is **a stick, not an artefact** — no crystal, no collar, no fist, no sleeve. It
runs off the bottom-right corner of the canvas, so the hand holding it is implied
off-screen rather than drawn. That's genre-normal (Heretic's staff and Doom's chainsaw
both crop the same way) and it removes the hardest thing in the tutorial to draw at this
size.

The **tip is charred**, and that is where spells come from. One `.aseprite` source with
two layers, exported as two PNGs:

| Layer | Export | Drawn how | Role |
|---|---|---|---|
| `body` | `wand_body.png` | full colour, DB32 | wooden stick + charred tip — never tinted |
| `ember` | `wand_ember.png` | greyscale, transparent elsewhere | glow inside the char, tinted per spell |

`draw_texture(wand_ember, origin, _color)` modulates the greyscale ember to the active
spell's colour, so the burnt tip glows in the spell's colour at rest while keeping its
drawn shading. Layers (rather than two source files) guarantee the two exports share a
canvas and register perfectly.

The always-on `draw_circle(tip, tip_radius, _color)` is therefore **removed** — the tinted
ember carries the resting colour. The procedural circle survives only as the muzzle-flash
bloom, and the fizzle smoke is untouched.

**Why the ember is still worth a second texture.** Without it the alternative is a fixed
brown stick with a flat procedural disc floating at its end — the "brown stick, coloured
dot" read this design set out to avoid. The ember costs roughly fifteen extra pixels to
draw and no code at all, since the modulate path already exists.

**Why no ADR for the modulate trick:** it is an implementation detail of the swap
ADR-0022 already sanctioned, not a new pattern. If the projectile billboard adopts the
same approach and a third case appears, that is the point to write it up with evidence.

### 4. Snap position to whole native pixels

Walk-bob sets `position` from `sin()`, i.e. to fractional pixels. Invisible on a
procedural circle; on a pixel sprite it resamples — rows of pixels duplicate and drop as
the wand moves, so it appears to warp. Fixed locally:

```gdscript
static func snapped_position(rest: Vector2, offset: Vector2) -> Vector2:
    return (rest + offset).round()
```

Motion becomes steppy in 1-native-pixel increments (2–3 screen pixels after the integer
upscale). That is authentic — Doom and Hexen viewmodels step exactly like this — and it is
the artifact ADR-0028's whole discipline exists to prevent.

Rejected: the project-wide `rendering/2d/snap/snap_2d_transforms_to_pixel` setting. It
would fix every canvas item at once, but it is a global rendering-behaviour change in
[ADR-0003](../adr/0003-retro-rendering-via-project-settings.md)'s territory and would
silently alter the crosshair's motion too.

## The code change

`scenes/ui/weapon_view.gd`:

```gdscript
func _draw() -> void:
    var origin: Vector2 = Vector2(size.x * 0.5, size.y) + sprite_offset
    if wand_body != null:
        draw_texture(wand_body, origin)
    if wand_ember != null:
        draw_texture(wand_ember, origin, _color)

    var tip: Vector2 = tip_position()
    if _flash > 0.0:
        draw_circle(tip, tip_radius + tip_radius * 2.0 * _flash,
                    Color(_color.r, _color.g, _color.b, _flash))
    # fizzle smoke: unchanged
```

Export surface, all editor-wired per
[ADR-0019](../adr/0019-editor-wired-node-references.md):

| Export | Default | Purpose |
|---|---|---|
| `wand_body: Texture2D` | `null` | **new** — wooden stick + charred tip |
| `wand_ember: Texture2D` | `null` | **new** — greyscale ember, modulated |
| `sprite_offset: Vector2` | `(4, -96)` | **new** — texture top-left relative to bottom-centre |
| `tip_offset: Vector2` | `(28, 10)` | **new** — ember core within the 96×96 canvas |
| `tip_radius: float` | `9.0` | kept — sizes the flash bloom and smoke puffs |
| `shaft_length`, `shaft_width` | — | **deleted** |
| `player_body`, bob / recoil / fizzle / switch | — | unchanged |

The defaults place the canvas at screen x 324–420 with its bottom edge flush to the screen
bottom, so the stick enters from the bottom of the screen and its ember lands at
(352, 274) — 32px right of centre, well below the crosshair. Because both offsets are
integers, `tip_position()` is integral too, so the flash bloom's edge does not shimmer
against the snapped sprite.

`tip_offset` was **corrected from (26, 8) to (28, 10) after the art landed.** The planned
value was a guess made before the ember existed; reading the shipped `wand_ember.png` put
its white core at exactly (28, 10). Left uncorrected, the muzzle flash and fizzle smoke
would have anchored 2–3 native pixels up-and-left of the glow they are supposed to come
from — 5–7 screen pixels after the integer upscale, and clearly visible. This is the drift
the plan flagged as a risk, and it is worth re-deriving the anchor from the PNG rather than
trusting the planned number whenever this art is redrawn.

## Pixel placement guide

Each character below is a **4×4 pixel block** of the 96×96 canvas, so the grid is 24×24
blocks. This is the coarse silhouette to block in first, not a pixel-exact spec — the
tutorial carries a full-resolution version alongside the drawing steps.

```
       0    5   10   15   20
       v    v    v    v    v
  00 | ........................
  01 | .....bb.................   b  charred wood  ┐
  02 | .....be.................   =  wood lit edge │ body layer
  03 | ......bb................   #  wood shadow   ┘
  04 | ......bb................
  05 | .......=#...............   e  ember → ember layer
  06 | .......=#...............      (draw near-white; only the
  07 | ........=#..............       shading in greys, so the
  08 | ........=#..............       spell tint multiplies bright)
  09 | .........=#.............
  10 | .........=#.............
  11 | ..........=#............
  12 | ..........=#............
  13 | ...........=#...........
  14 | ...........=#...........
  15 | ............=#..........
  16 | ............=#..........
  17 | .............=#.........
  18 | .............=#.........
  19 | ..............=#........
  20 | ..............=#........
  21 | ...............=#.......
  22 | ...............=#.......
  23 | ................=#......
```

Two things this encodes deliberately:

- **The slope is 1 across per 2 down, with every vertical run exactly 2.** That regularity
  is what makes a pixel diagonal read as a straight line; runs of `2,2,1,2,3,2` are what
  reads as a jagged staircase. The tutorial gives the same slope at full resolution.
- **`tip_offset` is derived from this grid.** The ember sits on the stick's centreline
  just inside the burnt end, at pixel (28, 10) — exactly the export default. The bloom
  radiates from there and spills past the end of the stick, which is what a muzzle flash
  should do. If the ember moves while drawing, its new centre is read off Aseprite's
  status bar and the export updated to match.

The stick runs off the **bottom edge** of the canvas, so it needs no bottom cap — the
hand holding it is implied off-screen.

## Tests

TDD. All eight existing tests in `test/test_weapon_view.gd` stay green untouched — the
spell-colour tracking, the pure bob math, and the fizzle/switch feedback are all
unaffected. New assertions, written first:

- `snapped_position()` rounds to whole pixels, including across the negative and `.5`
  boundaries
- `tip_position()` tracks `sprite_offset` and `tip_offset`
- `tip_position()` is integral when both offsets are integral — the anti-shimmer guarantee

Drawn pixels are not asserted: there is no draw context in a headless GUT run, and the
suite's existing stance is to assert state rather than layout.

Baseline before starting: **228/228 passing**.

## Assets

```
assets/ui/viewmodel/
  wand.aseprite          96×96, layers "body" + "ember"
  wand_body.png   + .import
  wand_ember.png  + .import
```

Import settings per ADR-0028: `compress/mode=0` (Lossless), `mipmaps/generate=false`.
Additionally `detect_3d/compress_to=0` — the spell icons show Godot leaves this at `1`,
which silently converts a texture to lossy VRAM compression the moment it touches a 3D
node. These two are HUD-only and never will, so the trap is disarmed outright rather than
left armed and harmless.

## Order of work

The tutorial ships first so drawing and coding overlap, keeping the "no wand on screen"
window short. Tutorial structure follows the spell-icon precedent — numbered step cards,
callouts for traps, and an ASCII placement grid at each stage so there is never a blank
canvas to stare at.

1. This plan → presented via lavish → approved
2. `docs/tutorials/draw-wand-viewmodel-in-aseprite.html` → presented via lavish → drawing
   begins. Carries a full-resolution ASCII placement grid per drawing stage, not just the
   coarse block map above.
3. TDD code change to `weapon_view.gd` + `test/test_weapon_view.gd`
4. Editor hand-off: assign both textures on `Control/WeaponView` in `scenes/ui/HUD.tscn`,
   tune `sprite_offset` / `tip_offset`, save
5. `.import` verification, legibility pass, full suite

Roughly 11 files — a single PR under the 12-file limit.

## Deliberately out of scope

- **The Aseprite Wizard addon (ADR-0027) is still not installed.** This is one static
  frame per layer; native PNG import covers it. Still deferred to the enemy billboard.
- **Cast/idle animation frames.** The wand's motion stays transform-only per ADR-0022 —
  recoil, bob, wiggle and switch-drop all move `position`. No sprite frames.
- **Tinting the body.** Only the ember responds to spell colour; the wood and char are
  fixed DB32 colours.
- **A drawn hand.** The stick crops at the bottom edge and the hand is implied. Adding one
  later is art-only — no code or offset changes.
- **The projectile billboard**, which may want the same modulate trick — tracked
  separately in [`projectile-color-and-billboard.md`](projectile-color-and-billboard.md).
