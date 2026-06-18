# Plan — Spell Projectiles as Tinted Billboard Sprites

> Status: Accepted (scripts + tests implemented; editor swap handed off via
> `docs/tutorials/projectile-billboard-sprite.html`). No new ADR — applies
> [ADR-0003](../adr/0003-retro-rendering-via-project-settings.md) (billboards) and
> [ADR-0020](../adr/0020-projectile-spawn-factory.md) (spawn factory).

## Context

Player spell projectiles were a plain white 3D `SphereMesh`, off-aesthetic and
ignoring spell identity. They now render as a **billboard `Sprite3D`** that faces the
camera, **tinted to the firing spell's color** (orange Firebolt, blue Lightning), with
a **subtle pulse** — matching the Hexen reference. The texture is a **procedural glow**
generated in code (no art asset; drop-in for a future PNG).

`projectile.gd` is shared by the player and enemy projectile scenes; sprite logic
**no-ops when no sprite is wired**, so any future non-sprite projectile is safe.
Enemy projectiles get the same billboard treatment, tinted from a new
data-driven `EnemyData.projectile_color` (orange on the ranged caster).

## What changed (text — agent)

- `scenes/spells/projectile.gd` — `@export var sprite: Sprite3D` + pulse exports;
  `spawn()` gains an optional `color` (default white, keeps enemy callers working);
  `set_tint()` modulates the sprite (no-op if null); `_ready()` assigns
  `make_glow_texture()`; `_process()` pulses `sprite.scale` (visual only — collision
  untouched). Pure helpers `make_glow_texture()` and `pulse_scale()`.
- `scenes/player/spell_caster.gd` — `_do_cast()` passes `spell.color` to `spawn`.
- `scripts/data/enemy_data.gd` — new `projectile_color` field;
  `resources/enemies/ranged_caster.tres` sets it orange; `scenes/enemies/enemy.gd`
  `fire_at()` passes `data.projectile_color`.
- `test/test_projectile.gd` + `test/test_enemy_data.gd` — tint applies / safe no-op,
  glow texture sized, pulse bounds, enemy color default. Full GUT suite green (125 tests).

## Editor hand-off (human)

`docs/tutorials/projectile-billboard-sprite.html` (Parts A + B) — in both
`projectile.tscn` and `enemy_projectile.tscn`, replace `MeshInstance3D` with a
`Sprite3D` (billboard, unshaded, alpha-blended, nearest, pixel size ~0.01, no
texture), keep `CollisionShape3D`, and wire the root's **Sprite** export to it.

## Verification

1. GUT suite green.
2. Run the game: Firebolt → orange pulsing billboard from the wand; Lightning (key 2)
   → blue; enemy projectiles unchanged; bolts still damage enemies.

## Out of scope

Per-spell PNG art, impact/trail effects, projectile rotation.
