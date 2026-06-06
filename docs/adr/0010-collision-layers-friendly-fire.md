# ADR-0010: Collision layers for friendly-fire prevention

- **Status:** Proposed
- **Date:** 2026-06-06

## Context

Projectile combat requires friendly-fire prevention: the player's firebolt must not hit the player; future enemy projectiles must not hit enemies. We need a clear, code-free way to enforce this collision behavior without introducing coupling or runtime logic.

## Decision

We will use Godot 3D physics collision layers and masks exclusively to enforce friendly-fire rules. Named layers are:
- Layer 1 = `world` (static geometry, level obstacles)
- Layer 2 = `player` (player body)
- Layer 3 = `enemy` (all enemies)
- Layer 4 = `player_projectile` (projectiles cast by the player)
- Layer 5 = `enemy_projectile` (projectiles cast by enemies, future)

A player projectile is placed on layer 4 with a collision mask covering only world(1) and enemy(3). An enemy projectile sits on layer 5 with a mask covering world(1) and player(2). The player body sits on layer 2; enemies sit on layer 3. Collision is enforced entirely by the layer/mask configuration—no team flag enum or script-side team checks needed.

## Alternatives considered

- **Team flag enum in projectile script** — adds coupling and runtime logic to determine who to hit; less efficient and harder to debug.
- **Collision groups (Godot named groups)** — less precise than layer bitmasks for enforcing physics exclusions.

## Consequences

- **Benefit:** Zero runtime cost, configuration is purely declarative in project.godot [layer_names].
- **Benefit:** Easy to visualize and debug in the Godot Physics debugger (shows which layer each body is on).
- **Downside:** Layer names must be kept in sync between project.godot and any documentation or comments that describe them.
- **Future impact:** Any new projectile type or AoE spell must respect this layer scheme to avoid friendly fire.
