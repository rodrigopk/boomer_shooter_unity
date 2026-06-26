# Fall Damage — Player & Enemies

> Decision of record: [ADR-0025](../adr/0025-fall-damage-model.md). Status: **Implemented**.

## Context

`Player` and `Enemy` (both `CharacterBody3D`) already integrate gravity but took no
damage from falling. We added fall damage that makes high drops matter for traversal
without punishing ordinary jumps, and that stays correct if jump-height/speed powerups
are added later.

A normal jump (`jump_velocity = 4.5`) lands at ~4.5 m/s, so the safe threshold sits
above that. Falls land faster: `v = √(2·g·h)` with `default_gravity = 9.8`.

## Design (as built)

- **Shared pure helper** `scripts/components/fall_damage.gd` (`class_name FallDamage
  extends RefCounted`), unit-testable without a physics world:
  - `safe_impact_speed(jump_velocity) = max(jump_velocity + SAFE_MARGIN, BASE_SAFE_SPEED)`
    — `SAFE_MARGIN = 1.5`, `BASE_SAFE_SPEED = 6.0`. Derived per-actor so a jump-height
    powerup lifts the threshold in lockstep with the higher landing speed → boosted jumps
    stay harmless. Speed powerups never matter (only `velocity.y` is measured).
  - `damage_for_speed(impact_speed, max_health, jump_velocity)` — linear in excess speed
    (`DAMAGE_PER_SPEED = 5.0` HP/(m/s), calibrated for `REFERENCE_HEALTH = 100`), then
    scaled by `max_health / 100` so a fall removes the same fraction of HP from any actor.
    Player falls: ~5 m ≈ 20, ~10 m ≈ 40, ~20 m ≈ 69.
- **Player** (`scenes/player/player.gd`) and **Enemy** (`scenes/enemies/enemy.gd`):
  each samples `_fall_speed = -velocity.y` while airborne (before `move_and_slide()`
  zeroes it) and, on the airborne → grounded transition, applies
  `FallDamage.damage_for_speed(...)` via its `Health` component with `source = null`
  (a fall is not an attacker → no false aggro). Player passes its live `jump_velocity`;
  enemies pass `0.0` (they don't jump).

## Tests

`test/test_fall_damage.gd` covers the pure contract: safe threshold derivation, normal &
powered-up jumps deal 0, linear scaling above threshold, max-HP scaling, upward-velocity
safety, and monotonicity. Full GUT suite green (223 tests).

## Verification

- `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit` → all pass.
- Manual playtest (debug arena/platforming levels): normal jump → no HP loss; tall drop →
  sensible HP loss; enemy walked off a ledge takes proportional damage / can die on a big
  fall; HUD updates via the existing `player_health_changed` path.

> Note: `FallDamage`'s `class_name` is registered in the global class cache the next time
> the Godot editor scans the project; the cache entry was added so headless tests resolve
> the symbol.
