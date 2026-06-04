# ADR-0001: Projectile- and magic-based combat, not hitscan

- **Status:** Accepted
- **Date:** 2026-06-04

## Context

The game is a retro first-person "boomer shooter" inspired by **Hexen** and
**The Elder Scrolls: Arena**. A core identity question for any shooter is how
attacks resolve: **hitscan** (the hit is computed instantly along a ray the
moment you fire, as in most gun-based shooters) or **projectile** (a physical
object travels through the world and can be dodged, as with fireballs and magic
bolts). This choice shapes enemy design, level pacing, and the feel of combat.

## Decision

We will build combat around **travelling projectiles and magic**, not hitscan.
Attacks spawn a projectile (e.g. an `Area3D` that flies and deals damage on
contact). This applies to both the player's spells and enemy attacks.

## Alternatives considered

- **Hitscan** — simpler to implement and the genre default, but it removes the
  dodge-and-weave combat that defines the Hexen feel we want, and makes enemy
  fire trivial to model but boring to fight.
- **Hybrid (some hitscan, some projectile)** — added complexity with no MVP
  benefit; can be revisited post-MVP if a specific weapon needs it.

## Consequences

- Combat has spatial, dodgeable depth that matches the intended retro-fantasy
  feel.
- Requires projectile scenes/scripts, collision handling, and travel-time
  tuning — more moving parts than hitscan.
- Enemy AI and level design must account for projectile speed and dodging.
