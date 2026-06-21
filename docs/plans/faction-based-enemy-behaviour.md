# Plan: Faction-Based Enemy Behaviour

- **Status:** Implemented
- **Decision of record:** [ADR-0024](../adr/0024-faction-based-enemy-behaviour.md)

## Context

Enemies were hard-wired to the player: every AI state called `enemy.get_player()`
and engaged on sight within `detection_range`, with no notion of teams, no
behaviour outside combat, and no attacker identity on damage. This plan replaces
that with a faction system whose relationships drive behaviour, a perception-gated
combat model, and a non-combat life cycle — see ADR-0024 for the decision and
alternatives.

Factions: `PLAYER` (player only), `GOBLINOID` (melee chaser), `CULTIST` (ranged
caster). Player is HOSTILE to both; goblinoid/cultist are NEUTRAL; every faction is
FRIENDLY to itself.

## Phase 1 — Factions, perception, aggro-gating, de-aggro

- `scripts/factions.gd` — `Factions` static helper: `Faction`/`Relation` enums, the
  `RELATIONS` matrix, `relation/is_hostile/is_friendly/is_neutral`, `group_name`,
  `of(actor)`.
- Faction membership: `EnemyData.faction` (melee→GOBLINOID, ranged→CULTIST),
  `Player.faction = PLAYER`; actors join a `faction_N` group on `_ready`.
- Damage source: `Health.take_damage(amount, source=null)` and
  `damaged(amount, source)`, threaded through `projectile.gd`, `cone_area.gd`,
  enemy melee, and the player `SpellCaster`.
- Perception/targeting on `enemy.gd`: `find_nearest_hostile()` (hostile-faction
  groups, range + LOS, throttled), pure static `select_target()`, and
  `get_target / acquire_target / lose_target / track_target` with a grace timer.
- `IdleState` (new); both archetypes start in `idle` and enter combat only on
  perception or attack. Combat states retargeted to `get_target()` with de-aggro
  back to idle. `_on_attacked(amount, source)` aggros a hostile attacker, never
  own/friendly faction.
- Tests: `test_factions.gd`, `test_enemy_perception.gd`, updated `test_health.gd`.

## Phase 2 — Patrol + idle non-combat life

- Auto-probe at spawn (`enemy.gd`): rays along a cardinal/diagonal fan find the
  longest clear axis through the spawn point; pure static `compute_patrol_endpoints()`.
- `PatrolState` (new): paces between the two extremities, pausing
  `patrol_pause_time` at each. `IdleState` sets out to patrol after `idle_time`.
- `EnemyData` tunables (default 0 → idle only): `patrol_axis_max_length`,
  `patrol_pause_time`, `idle_time`.
- Tests: `test_patrol.gd`.

## Phase 3 — Socialize, neutral-avoid, friendly-assist

- Friendly assist: `EventBus.faction_engaged(actor, target)` emitted on
  `acquire_target`; at-peace friendly members within `ASSIST_RADIUS` join in.
- `SocializeState` (new): approach a friendly partner, stand together
  `socialize_time`, return to idle. Interrupted by any sighted hostile.
- Neutral-avoid: pure static `separation_velocity()` applied in non-combat states
  via `apply_neutral_avoidance()`.
- `EnemyData.socialize_time` (default 0 → no socializing).
- Tests: `test_social_steering.gd`.

## Verification

- Unit: `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit` —
  184/184 passing.
- Manual playtest per phase (running game, watching `logs/game.log`): factions
  ignore/engage/retaliate/de-aggro correctly (P1); undisturbed enemies pace the
  room and pause at the ends (P2); same-faction members socialize when safe,
  neutrals keep apart, and shooting one pulls nearby allies into the fight (P3).
