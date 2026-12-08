# ADR-0031: Spell-driven enemy death animations

- **Status:** Accepted
- **Date:** 2026-12-08

## Context

Enemies currently disappear on death. Firebolt kills should replace the enemy
sprite with a featureless black humanoid, arms raised and engulfed in flames.
The figure collapses as the flames die down and leaves a pile of ashes.
Lightning, Cone of Cold, and future spells can have their own animations.

## Decision

Give `SpellData` an optional death animation backed by Godot's existing
`SpriteFrames` resource. Projectiles and cone ticks pass that selection through
the existing damage call. Health makes the lethal hit's selection available
before emitting its existing death signal. An empty selection keeps the current
instant disappearance, including for melee and fall damage.

At death, the enemy emits its existing death event and is removed on the
usual schedule. A separate billboard at the enemy's location plays the
animation once and holds its final frame until the level resets. The billboard
is visual only and has no collision or combat behavior.

Assign the fire animation to Firebolt first. Author the animation as a
128×128 DawnBringer 32 billboard sequence with an editable Aseprite source.
Keep a consistent ground anchor while the silhouette collapses into ashes.

## Alternatives considered

- **Central damage-type registry.** A registry would let spells share effects by
  name but would require a new registration step. Multiple spells can share the
  same `SpriteFrames` resource directly.
- **Keep the enemy alive while its death animation plays.** That would require
  guarding the enemy's physics, AI, collisions, and target selection for the
  remainder of the level. A separate billboard has none of those behaviors.

## Consequences

Adding an animation to a spell requires an art resource and a spell resource
assignment. Health carries an optional presentation resource alongside damage.
Each animated death leaves one billboard in the level until scene teardown.
Verify that the lethal hit wins when damage sources are mixed, both spell
delivery paths forward the animation, and the fire sequence ends on visible ashes.
