# ADR-0011: Player HP authority — game_state and health component

- **Status:** Proposed
- **Date:** 2026-06-06

## Context

ARCHITECTURE.md specifies game_state.gd as the authoritative store for player HP, mana, and win/lose state. health.gd is a reusable component used by both player and enemies for managing current/max HP and handling damage. Week 2 introduces game_state early (before mana and win/lose, which are Week 3–4) to establish the authoritative pattern. Mana and win/lose are out of scope for this week.

## Decision

We will give the player a reusable health.gd component (same pattern as enemies). The game_state.gd autoload will mirror the player's HP by subscribing to signals from the player's Health component and re-broadcasting `player_health_changed` on the EventBus. game_state will expose a `connect_to_player_health(health: Health)` method, called from player._ready(). Mana and win/lose states will be deferred to Week 3–4.

## Alternatives considered

- **Player health only in game_state with no health.gd component** — simpler in isolation, but breaks the reusable pattern used by enemies and makes it harder to integrate health-dependent mechanics (knockback, status effects) later.
- **Defer game_state entirely to Week 3** — rejected in favour of establishing the authoritative pattern now, so Week 3 only needs to add mana without refactoring HP.

## Consequences

- **Benefit:** Single source of truth (game_state) feeds the HUD and other systems in Week 3 without refactoring.
- **Benefit:** Player and enemies use the same reusable health.gd component, enabling code reuse and consistency.
- **Downside:** Introduces a second autoload (game_state) early; this is acceptable because it aligns with the architecture decision (ADR-0002) to use event_bus for decoupling.
- **Future impact:** Week 3 only adds mana to game_state; win/lose is added in Week 4 without changing the HP pattern.
