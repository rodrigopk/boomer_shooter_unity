# Plan: Dropped-Wand Pickup Art

- **Status:** Implemented
- **Date:** 2026-08-22
- **Deliverable:** `assets/textures/props/dropped_wand.aseprite` → `dropped_wand_body.png`
  + `dropped_wand_ember.png` (64×64, two layers) plus
  `docs/tutorials/dropped-wand-pickup-art.html`, plus a small `dropped_wand.gd` /
  `test_dropped_wand.gd` update and scene wiring in
  `scenes/items/dropped_wand.tscn` (editor hand-off).
- **Implements:** the resolution-budget derivation and import rules of
  [ADR-0028](../adr/0028-pixel-art-content-standards.md), applied to a fourth asset
  category the ADR's table doesn't name; reuses the body/ember split pattern from
  [`wand-viewmodel-sprite.md`](wand-viewmodel-sprite.md). Extends
  [`pixel-art-tooling.md`](../tooling/pixel-art-tooling.md) with gotcha 8. No new ADR —
  see [Why no ADR](#why-no-adr).

## Context

`scenes/items/dropped_wand.tscn` still shows a 16×16 `PlaceholderTexture2D` on its
`Sprite3D` — the last placeholder-art pickup left after the door, wall, wall v2, and
floor/ceiling passes. `dropped_wand.gd._tint()` currently multiplies the *whole* sprite
by the active spell's color:

```gdscript
func _tint() -> void:
	if sprite != null and wand != null and wand.spell != null:
		sprite.modulate = wand.spell.color
```

Two problems with drawing real art under that setup, raised before any pixels get drawn:

1. **Whole-sprite tint.** A detailed wand shape (wood shaft + tip) would have its wood
   turned green/blue/orange along with the tip. The first-person wand viewmodel
   (`weapon_view.gd`, ADR-0022, `wand-viewmodel-sprite.md`) already solved this by
   splitting the art into a never-tinted `wand_body` layer and a tinted greyscale
   `wand_ember` layer.
2. **Billboards can't lie flat.** `Sprite3D` billboards always face the camera upright —
   they cannot foreshorten to look like an object resting on the ground. A literal
   "wand lying on the floor" would look like a wand standing straight up out of the
   floor.

Resolved with Rodrigo: reuse the body/ember split (problem 1), and solve problem 2 by
depicting the wand **floating in the air at a 45° diagonal** (tip/ember up-right, hilt
down-left) rather than lying down — a pose baked directly into the art, no motion:

```
   *
  /
 /
```

Static pose only — Rodrigo confirmed no idle bob/rotation script is wanted, keeping this
pass the same shape as every prior art pass (art + minimal wiring, no gameplay logic
touched).

## Decisions

### 1. Split into `body` + `ember` layers, matching the viewmodel precedent exactly

One Aseprite source, two layers, exported to two PNGs with pixel-perfect registration —
the same recipe as `wand.aseprite` → `wand_body.png` / `wand_ember.png`
(`assets/ui/viewmodel/`, `wand-viewmodel-sprite.md`):

| Layer | Export | Drawn how | Role |
|---|---|---|---|
| `body` | `dropped_wand_body.png` | full colour, DB32, diagonal shaft + charred tip | never tinted |
| `ember` | `dropped_wand_ember.png` | greyscale, transparent elsewhere | glow in the char, tinted per spell |

This is the *pickup* icon — one shared asset recolored per spell — not the per-spell HUD
crosshair icons added in `a7269bf` (`assets/ui/spell_icons/`), which are a separate,
unrelated asset set.

### 2. Resolution: 64×64 for both layers, derived fresh — not borrowed from the wall/floor row

ADR-0028's table only covers three categories; a small floor pickup billboard is a
fourth. Deriving it the way ADR-0028 derived the enemy figure
(`pixel-art-tooling.md`'s own formula):

- 640×360 viewport, 75° vertical FOV → focal factor `360 / (2·tan(37.5°)) ≈ 235` (the
  same constant behind the enemy doc's "~105px tall at 4m").
- Target world size: **~0.5m** tip-to-hilt (a hand-wand's rough length). `Sprite3D`'s
  default `pixel_size` is `0.01` and is *not* overridden in `dropped_wand.tscn`, so a
  64px-diagonal drawing yields ≈0.64m — comfortably fits a 0.5m subject with padding.
- On-screen size across the range players actually see it: ~29px at 4m (first spotted),
  ~78px at 1.5m, ~117px right at the 1.0m interact radius (the `Area3D`'s
  `SphereShape3D`). Same shape as the enemy case — clean at typical distance,
  intentionally blocky only once standing on top of it (enemy's own headroom ratio at
  closest range is ~1.6×; ours is ~1.8× — same ballpark).
- 32×32 would already be mushy at the 4m "first spotted" distance; 64×64 is the smallest
  size that stays crisp there. It happens to match the existing "Wall / floor / ceiling
  tiles" row, but by coincidence of the math, not reuse of that category — this is a
  billboard sprite, not a tileable world-surface texture, so ADR-0028 rule 3's 32
  texels/m *tiling density* rule doesn't apply here (it doesn't apply to the enemy
  billboard either, for the same reason).

### 3. Import settings: the "3D world prop" variant, not the HUD variant

Verified against the real `door.png.import` (a 3D-world prop in the same category as
this pickup):

- `compress/mode = 0` (Lossless)
- `mipmaps/generate = true`
- `detect_3d/compress_to = 0` (the recurring "Detect 3D" trap)
- Node's own `texture_filter` stays `Nearest` (0) on both `Sprite3D`s.

This is the opposite of `wand_body.png` / `wand_ember.png`'s import settings
(`mipmaps/generate = false`, correct for a HUD/2D element per ADR-0028 rule 4). Worth
flagging explicitly since it's easy to copy the viewmodel's import settings by reflex —
the rule that actually governs is "3D world node vs. 2D canvas item," and this pickup is
the former.

### 4. Asset location: `assets/textures/props/`, alongside `door.aseprite` / `door.png`

The existing home for standalone 3D-world objects, as opposed to
`assets/textures/{walls,floors}/` (tileable materials) or `assets/ui/` (HUD/viewmodel).
New files: `dropped_wand.aseprite`, `dropped_wand_body.png`, `dropped_wand_ember.png`.

## Scene & script wiring is editor hand-off, not a text edit

`dropped_wand.tscn` needs a second `Sprite3D`. Never edited as text — delivered as
numbered editor instructions once the art exists:

- Rename the existing `Sprite` child (under `CollisionShape3D`) to `BodySprite`; assign
  `dropped_wand_body.png`.
- Add a sibling `Sprite3D` named `EmberSprite` with the **identical local transform**
  (position, no rotation/scale change) as `BodySprite` — both must line up pixel-for-
  pixel since they're two independent billboards, not one draw call like the HUD's
  `_draw()` overlay (see gotcha 8 below). Assign `dropped_wand_ember.png`. Both keep
  `billboard = 1`, `texture_filter = 0` (Nearest).
- Nudge the shared local Y from `0.5` to roughly `0.6` so the pose reads as hovering
  rather than embedded in the floor — a starting value; final height is Rodrigo's visual-
  tuning call in the 3D editor, same as prior passes.
- Re-wire the two `@export` node paths on the `DroppedWand` root via the Inspector.

### Script change — the one deviation from "art only"

Made necessary by Decision 1, flagged here per the Code Changes Protocol before editing:

`dropped_wand.gd` replaces the single `@export var sprite: Sprite3D` with `body_sprite`
and `ember_sprite`; `_tint()` targets only `ember_sprite`:

```gdscript
@export var body_sprite: Sprite3D
@export var ember_sprite: Sprite3D
...
func _tint() -> void:
	if ember_sprite != null and wand != null and wand.spell != null:
		ember_sprite.modulate = wand.spell.color
```

`test_dropped_wand.gd` needs no behavioral change — neither existing safety test
(`test_tint_is_safe_without_a_sprite`, `test_tint_is_safe_without_a_wand`) ever wires a
sprite, so both still exercise the null-safe path against the renamed `ember_sprite`.
Only the explanatory comment text changes (`sprite` → `ember_sprite`) for accuracy.
Baseline to preserve: **232/232 passing.**

## New tooling finding

`pixel-art-tooling.md` gets gotcha **8**: two `Sprite3D` billboards meant to overlay as
one object (this pickup's body + ember) get no automatic registration the way the HUD's
single `_draw()` call does — each node's transform (position, scale, `pixel_size`) must
match exactly, or the layers drift apart as the billboard rotates to face the camera.

## Order of work

1. This plan → presented via lavish → approved
2. `docs/tutorials/dropped-wand-pickup-art.html` → presented via lavish → drawing begins
3. Art: `assets/textures/props/dropped_wand.aseprite` (`body` + `ember` layers) →
   exported `dropped_wand_body.png` + `dropped_wand_ember.png`
4. Pixel-level review (Pillow) of both exports: palette compliance, no stray alpha,
   64×64 dims, registration between layers
5. Import verification on both PNGs: `compress/mode=0`, `detect_3d/compress_to=0`,
   `mipmaps/generate=true`
6. `dropped_wand.gd` / `test_dropped_wand.gd` script update (above)
7. Editor hand-off: rename `Sprite` → `BodySprite`, add `EmberSprite`, assign textures,
   nudge Y to ~0.6, re-wire the two exports, save
8. `pixel-art-tooling.md` gotcha 8 added
9. Full GUT suite run to confirm no regression (232/232 baseline); in-game verification
   is opportunistic only — the pickup only spawns after a wand-switch drop or a ranged
   enemy death, so it may not be reachable from a bare scene load

Comfortably under the 12-file limit: `.aseprite`, 2 `.png`, 2 `.import`, this plan, the
tutorial, `dropped_wand.gd`, `test_dropped_wand.gd`, `pixel-art-tooling.md`,
`docs/INDEX.md` — plus the human-driven `.tscn` diff.

## Deliberately out of scope

- **Idle bob/rotation animation.** Rodrigo chose the static baked-in pose.
- **Per-spell unique geometry.** Still one shared, tintable asset; only the ember color
  varies, same architecture as today.
- **Any change to interact radius, `pick_up()`, or the `EventBus` pickup flow.**
- **Touching `wand_body.png` / `wand_ember.png` or the HUD viewmodel in any way.**

## Why no ADR

- The body/ember split isn't a new pattern — `wand-viewmodel-sprite.md` established it
  already, itself a plan, not an ADR.
- The 64×64 number is a fresh application of ADR-0028's own derivation *method* to a
  fourth asset category, not a new method — the ADR's table was never meant to be
  exhaustive, and this is the plan-level call the wall/floor/enemy rows already implied
  is how uncovered categories get sized.
- Import settings are fully governed by ADR-0028 rule 4's existing 3D-vs-2D branch; this
  asset just falls on the 3D-world side of a rule that already exists, confirmed against
  the real `door.png.import`.
- ADR-0028 bodies are immutable once Accepted (stated in its own Alternatives section),
  so even adding a table row would need a superseding ADR — disproportionate for one
  derived number that fits an existing, explicitly-non-exhaustive pattern.
- The one genuinely new thing — two independent `Sprite3D`s needing matched transforms
  to register as one billboard — is exactly what gotchas 5–7 exist for, so it's a
  tooling.md addition, not architectural.
