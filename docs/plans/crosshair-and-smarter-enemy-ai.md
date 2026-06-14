# Plan: Spell-Indicator Crosshair + Smarter Enemy AI

- **Status:** Implemented
- **Related ADR:** [ADR-0021](../adr/0021-state-machine-component-for-enemy-ai.md)

## Context

Two polish refinements (Weeks 3–4 tuning — no brand-new mechanics):

1. A **minimal crosshair that doubles as a spell indicator** — a white center dot inside a
   ring tinted by the active spell's color (orange Firebolt, blue Lightning), recolored via
   `EventBus.active_spell_changed`.
2. **Smarter enemy AI** — the ranged caster **flees to cover when shot** (breaks line-of-sight,
   stops firing, resumes when safe); the melee chaser **circle-strafes** the player to dodge
   projectiles instead of beelining.

## What was built

### Crosshair (Workstream A)
- `SpellData.color: Color` (default white); orange on `firebolt.tres`, blue on `lightning.tres`.
- `scenes/ui/crosshair.gd` — a `Control` that draws a dot + spell-colored ring via `_draw()`,
  listening to `EventBus.active_spell_changed`.
- `spell_caster.gd` now emits `active_spell_changed` on `_ready()` so the ring is colored at spawn.
- Editor hand-off: `docs/tutorials/add-crosshair-node.html` (adds the centered `Crosshair` node to
  `HUD.tscn`).

### Smarter AI (Workstream B) — reusable state machine (ADR-0021)
- `scripts/components/state_machine.gd` + `state.gd` — generic, host-agnostic FSM.
- `scenes/enemies/states/` — `ChaseState`, `StrafeState` (melee); `RepositionState`, `FleeState`
  (ranged). States hold an (untyped, to avoid a `class_name` cycle) `enemy` reference.
- `enemy.gd` composes a `StateMachine` (built in code by archetype), exposes helpers
  (`get_player`, `stop_horizontal`, `fire_at`, `ranged_cooldown_ready`, `has_line_of_sight_to`,
  `los_clear`), and routes the `Health.damaged` signal to a flee transition.
- `health.gd` gained a local `damaged(amount)` signal.
- Additive `EnemyData` tactical fields: `strafe_distance`, `strafe_speed`, `orbit_flip_interval`
  (melee); `flee_speed`, `flee_dwell_time` (ranged). Tuned in the two `.tres`.
- LOS uses the physics space-state ray masked to layer 1 (world only, per ADR-0010) — no navmesh.

## Verification
- GUT suite: **108 tests green** (new: `test_state_machine`, `test_crosshair`, AI-state math,
  `health.damaged`, `EnemyData` tactical defaults, spell-caster initial emit).
- Level boots clean headless; both enemies build their FSM and log their starting state.
- Manual playtest (human): spell switch recolors the ring; ranged caster flees behind cover when
  shot then resumes; melee chaser circles and is harder to hit.
