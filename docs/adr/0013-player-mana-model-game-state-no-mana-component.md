# ADR-0013: Player mana model — game_state fields, no Mana component

- **Status:** Accepted
- **Date:** 2026-06-06

## Context

Week 3 introduces mana: the player's spell casts have a cost, and a HUD bar shows current / max mana. Two implementation shapes are possible: (a) a reusable `mana.gd` component analogous to `health.gd`, or (b) plain fields on the existing `game_state.gd` autoload.

`health.gd` earned its component status because both player *and* enemies share it — the Melee Chaser and the Ranged Caster both die when their `Health` hits zero. Mana has exactly one owner in the MVP: the player. No enemy tracks a resource pool.

ADR-0011 already anticipated this moment: "Week 3 only adds mana to game_state; win/lose is added in Week 4 without changing the HP pattern." Respecting that pre-blessed path avoids a refactor mid-week and keeps scope discipline (no new mechanics after Week 2).

## Decision

We will add mana as plain fields and methods on `game_state.gd`:

- `var current_mana: int`
- `var max_mana: int`
- `var _mana_regen_rate: float` (tunable constant, e.g. 8.0 mana/sec)
- `func try_spend_mana(cost: int) -> bool` — returns `false` and does nothing if insufficient; otherwise subtracts `cost`, emits `EventBus.player_mana_changed(current_mana, max_mana)`, and returns `true`.
- Regen via `_process(delta)`: accumulate a float, apply as int, clamp to `max_mana`, emit `player_mana_changed` on change.
- On `_ready`: emit `player_mana_changed` once so the HUD seeds correctly.

`spell_caster.gd` calls `GameState.try_spend_mana(spell.mana_cost)` before spawning; if `false`, it logs and returns without firing or starting cooldown.

We will **not** create a `Mana` component script.

## Alternatives considered

- **`mana.gd` component, mirroring `health.gd`** — principled from a reuse standpoint, but speculative generality for the MVP: no enemy uses a resource pool. A component adds a new autoload-or-scene-node design question with no consumer. Rejected as "new mechanics" creep.
- **Mana as a field on `player.gd`** — bypasses the authoritative `game_state` pattern (ADR-0011) and requires the HUD to reach into the player node directly, breaking ADR-0002 decoupling. Rejected.

## Consequences

- **Benefit:** No refactor of the HP pattern; `game_state` remains the single authoritative source for all player vitals (HP + mana), consistent with ADR-0011.
- **Benefit:** `spell_caster.gd` already references autoloads (`Log`); referencing `GameState` is the same established pattern, no new coupling shape.
- **Downside:** If a future enemy or second player character needs a resource pool, we would refactor mana into a component at that time. Acceptable; documented here as the known future cost.
- **Future impact:** The `try_spend_mana` API and the `player_mana_changed` EventBus signal are the stable interface; a future `Mana` component would implement the same surface and the HUD / spell_caster callers would be unchanged.
