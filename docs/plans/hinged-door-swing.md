# Plan: Hinged Door Swing + Solid Doors

- **Status:** Implemented
- **Date:** 2026-12-25
- **Touches:** `scripts/door.gd`, `test/test_door.gd`, `scenes/spells/projectile.gd`,
  `test/` (projectile sweep test). No `.tscn` edits needed, and no new ADR (see below).

## Context

`Door.open()` currently **hides** `door_mesh` and turns its CSG collision off, so the door
vanishes instantly. Closed doors are already solid: the `CSGBox3D` `use_collision` body
sits on physics layer 1 (`world`). That layer blocks the player (mask 1), enemies
(mask 1), player bolts (mask 5), enemy bolts (mask 3), cone beams, and enemy
line-of-sight ray checks (`WORLD_LAYER_MASK`).

When we animate the door, it will stay in the world while it swings and after it opens.
So the collision has to move with it and stay on.

There is also one gap where a projectile can pass through a door. `Projectile` only
checks the path it covers in each physics tick **when the spell has impact frames**.
Without them, the bolt jumps ahead each tick and only detects overlaps where it lands.
A 0.3 m door is thinner than one tick of travel at the speeds we use (15 m/s is
0.25 m/tick; lightning at 40 m/s is 0.67 m/tick). So an enemy's legacy bolt, or any
future spell without impact art, can skip right over a door.

## Behaviour

- **Open:** the door leaf rotates 90° about a vertical hinge at one edge of the doorway.
  It swings *inward*, away from the side the player approaches from. It takes about
  **2.0 s** with ease-out, like a heavy door that settles.
- **Close:** the same swing in reverse.
- **Interrupted toggle:** if open/close is called mid-swing, the leaf turns back from its
  current angle. It never jumps.
- **Collision is always on.** It is on while closed, during the swing, and while open.
  When open, the leaf rests against the hinge side of the doorway, so the passage stays
  clear. The hinge sits at the leaf's back corner, so the open leaf lies inside the
  doorway's width and doesn't clip into the side wall.
- **Handle opposite the hinge.** `CSGBox3D` maps the image's right edge onto the front face's
  −X side, which is the default hinge. So `door.png` and `door.aseprite` were mirrored
  horizontally to put the ring handle on the swinging (+X) edge.
- `is_open()` still flips immediately when open/close is called. Gameplay (level exit,
  levers) is unchanged.

## How (text only, no scene rewiring)

The **hinge** is a pivot point. Rotating the door means rotating its transform around
that point instead of around the door's own centre.

1. `door.gd` gains three tunables, with defaults that fit every existing door:
   - `@export_enum("Left", "Right") var hinge_side` (default `Left`, the −X edge in the
     Door's local space).
   - `@export var swing_inward: bool = true`: swing toward local −Z, away from the
     approach side in every current level (player spawns sit at +Z).
   - `@export var swing_duration: float = 2.0`. Raised from 1.0 s to match the
     door-opening sound added afterwards.
2. On `_ready`, the door caches `door_mesh`'s closed transform. It reads the leaf width
   and thickness from the `CSGBox3D` `size`, and from those it finds the hinge point at
   the back corner.
3. A `Tween` animates an `_angle` (0 → 90°). Each step sets
   `door_mesh.transform = hinge_rotation(_angle) * closed_transform`. CSG root shapes push
   their transform to their physics body on every change, so the collision follows the
   visual with no extra nodes.
4. The rotation math is a **pure static function**, `swung_transform(closed, hinge_point,
   angle)`, so we can unit-test it without a scene tree.
5. `projectile.gd`: always check the path covered each tick, and keep the surface-impact
   burst only when the spell has impact frames. This closes the door-tunnelling gap for
   every projectile type.

## Tests (GUT, written first)

- The swung transform at 0° equals the closed transform. At 90° the leaf centre sits
  half a width along −Z from the hinge, and the hinge corner doesn't move.
- `hinge_side = Right` and `swing_inward = false` mirror the result.
- After `open()` plus the swing time, the mesh stays **visible** with `use_collision`
  still true, at a 90° yaw. After `close()`, it's back at the closed transform.
- Calling `close()` mid-swing reverses from the current angle.
- Existing door tests change: "open hides the mesh" becomes "open swings the mesh and
  keeps it solid".
- A projectile without impact frames, fired at a 0.3 m static box at 40 m/s, is stopped
  and freed instead of appearing on the far side.

## Verification

- Full GUT suite green.
- Headless probe in `level_01` and `torch_keep`: after opening, a world-mask ray through
  the doorway centre is **clear**, and a ray along the hinge side **hits** the leaf.
- Run the title → play → win/lose → restart loop.
- A visual check of the swing is the human's call (Godot editor play mode). We'll use
  in-game screenshots if you delegate that.

## Known tradeoffs (not fixed here)

- A leaf swinging into an actor standing in its arc pushes through them for a frame. The
  character's next `move_and_slide` pushes it back out. The levers sit on the approach
  side, so the player is never in the arc when pulling one.
- The debug platforming door is 8 m wide and will swing as one huge leaf. It's only a
  debug level.
- No creak sound. That could be a follow-up through `AudioManager`.

## Why no ADR

There is no new autoload, communication pattern, resource schema, or dependency. This
change animates an existing component with new tunables, and fixes a bug in the
projectile collision check.
