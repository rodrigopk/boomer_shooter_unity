# ADR-0020: Shared projectile spawn factory

- **Status:** Accepted
- **Date:** 2026-06-14

## Context

Two systems spawn projectiles, and each reimplements the same sequence:

- `spell_caster.gd` `_do_cast()` — the player casting a spell.
- `enemy.gd` `_fire_at()` — a ranged enemy attacking.

Both do: instantiate a `PackedScene` → null-check the instance → add it to the scene
tree root → set its `global_position` → compute a normalized direction → call
`launch(dir, speed, damage)` → (caller-specific bookkeeping like cooldown/log). The two
copies can drift — e.g. one could fix a spawn bug or change the parent the other misses —
and `enemy._fire_at()` currently uses an untyped local for the instance, breaking the
project's static-typing convention.

The differences between the two callers are small and parameterizable: the spawn
*position* (enemy fires from a muzzle-height offset, the caster from a muzzle node) and
the direction vector. Everything structural is identical.

## Decision

We will add a static factory to `projectile.gd` that owns the structural spawn sequence:

```gdscript
static func spawn(scene: PackedScene, from: Vector3, dir: Vector3,
                  speed: float, damage: int) -> Projectile
```

It instantiates and type-checks the scene, adds the projectile to the active scene tree,
positions it at `from`, launches it along `dir` with `speed`/`damage`, and returns the
`Projectile` (or `null` on failure). Both callers reduce to building `from`/`dir` and
calling `Projectile.spawn(...)`; caller-specific concerns (mana, cooldown, logging) stay
with the caller. This also resolves the untyped-local convention break for free.

## Alternatives considered

- **A spawner autoload / global manager** — over-engineered for a one-function concern and
  adds singleton coupling we don't need; rejected on the same grounds as the CastManager
  alternative in ADR-0012.
- **A free function in a `utils.gd`** — a static method on `Projectile` keeps the spawn
  logic next to the type it produces and the `LIFETIME`/`launch` API it depends on; a loose
  util file is less cohesive.
- **Status quo (duplicated inline)** — rejected: two copies that can drift, plus the
  existing typing inconsistency.

## Consequences

- **Benefit:** one definition of "how a projectile enters the world"; player and enemy spawn
  paths can no longer diverge by accident.
- **Benefit:** both call sites shrink to a single line; the untyped local in `enemy.gd` is
  eliminated.
- **Benefit:** a future third caster (e.g. a trap or another enemy) reuses the same factory.
- **Downside:** the factory must stay generic — caller-specific behavior must not leak into
  it; the `from`/`dir` split is the agreed seam.
- **Neutral:** projectiles are still added to the scene-tree root, unchanged from today
  (consistent with ADR-0012); this ADR does not revisit projectile ownership.
