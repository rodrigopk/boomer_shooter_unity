# ADR-0012: Spell-caster component pattern

- **Status:** Accepted
- **Date:** 2026-06-06

## Context

The player needs to cast spells. The casting logic—reading input, enforcing cooldown, spawning a projectile—could live inline in player.gd as additional methods, or in a dedicated component script attached as a child node. Each choice has tradeoffs in cohesion and reusability.

## Decision

We will create a dedicated spell_caster.gd component (extends Node3D) attached as a child of the player. It holds an exported SpellData property, listens for the `cast_spell` input action, enforces cooldown, and spawns the projectile into the scene tree root (not as a child of the player body). player.gd remains a movement controller only, handling movement and jump input.

## Alternatives considered

- **Inline casting logic in player.gd** — simpler initially, but mixes movement and combat responsibilities, making it harder to test and maintain; violates single-responsibility principle.
- **Global CastManager autoload** — over-engineered for MVP; adds unnecessary singleton coupling when a component attached to the player is sufficient.

## Consequences

- **Benefit:** player.gd stays small and focused on movement only, easier to reason about and test.
- **Benefit:** Second spell in Week 3 only requires adding a second spell_caster component child or swapping the exported SpellData, no refactoring.
- **Benefit:** Future enemies that cast spells can reuse the same spell_caster.gd component.
- **Downside:** Adds a child node to the player scene; requires clear documentation of the player scene structure.
- **Future impact:** Chaining spells, spell switching, and mana gating (Week 3) all become independent addons to spell_caster.gd without touching player.gd.
