# Plan: Combat Telemetry, Bot Playtests & Enemy Combat AI Tuning

- **Status:** Implemented. Human playtest done; eased after it (see Results). The Ice Cone
  bug is split out into [its own plan](ice-cone-hit-test-fix.md).
- **Related ADRs:** [ADR-0021](../adr/0021-state-machine-component-for-enemy-ai.md) (state machine),
  [ADR-0024](../adr/0024-faction-based-enemy-behaviour.md) (factions),
  [ADR-0026](../adr/0026-leveled-tagged-logging-and-event-bus-tracing.md) (logging),
  [ADR-0030](../adr/0030-combat-telemetry-and-bot-playtests.md) (telemetry + bot tooling)

## Problem

Enemies are not a threat:

1. **Melee chasers never hit.** `ChaseState` hands off to `StrafeState` at
   `strafe_distance = 6 m`, and strafe holds an orbit of 4.8–6 m indefinitely. Damage only
   lands from the `Hitbox` — a **0.6 m sphere** using `body_entered`, so it fires only when
   the player *walks into* the chaser, and never repeats while touching.
   **Measured:** headless run of `debug_combat_arena_run.tscn`, player standing still, 3
   chasers engaged for 20 s → **0 melee hits**.
2. **Ranged casters mostly hide.** *Every* hit sends a caster to `FleeState`
   (flee speed 4 vs. move speed 2). It only returns after 1.5 s *continuously* out of
   sight, and any further hit restarts the flee. In `RepositionState` it stands still
   inside its distance band, which makes it easy to hit, which triggers another flee.

We need (a) a way to **record what enemies do** during a playthrough, (b) a way for the
agent to **play the game repeatedly** to generate that data, and (c) **AI changes tuned
against measured targets** so combat is challenging but not impossible.

## Part A — Combat telemetry (debug-only)

A `CombatTelemetry` recorder that writes one **JSON-Lines** file per run to
`boomer-shooter-game/logs/telemetry/<datetime>_<scene>.jsonl` (gitignored, like `game.log`).

- **Off by default.** Enabled by a command-line user arg (`-- --telemetry`) or the bot
  (Part B). Works for **human playthroughs too** — you can play normally with the flag
  and I analyse your run.
- **Samples** at 10 Hz: for every enemy and the player — position, velocity, HP, AI state,
  target distance, line-of-sight to target.
- **Events** (exact time): state change, enemy fired, melee hit, damage taken (with
  source), death, player HP change, run end (won/lost/timeout).
- Enemies announce attacks through two new `EventBus` signals — `enemy_attacked(enemy,
  kind)` and `enemy_state_changed(enemy, from, to)` — so the recorder never reaches into
  enemy internals (ADR-0002). `Log` traces them automatically.
- **Analysis:** `tools/analyze_telemetry.py` (stdlib-only Python) aggregates one or many
  runs into the metrics below and prints a table.

## Part B — Bot playtester ("BotPilot")

The agent "plays" by running a scripted bot many times, headless and faster than real
time (a 20 s fight simulates in under a second).

- `BotPilot` drives the real `Player` through the **same input actions** a human uses
  (`Input.action_press` for move/cast/interact, yaw/pitch rotation for aim), so nothing in
  the player code is bypassed.
- **Human-like limits** set by a skill profile resource (`BotProfile`, three `.tres`):

  | Profile | Reaction | Aim error | Turn rate | Tactics |
  |---|---|---|---|---|
  | Novice | 0.45 s | ±6° | 180°/s | Faces and shoots, backpedals slowly |
  | Average | 0.30 s | ±3.5° | 300°/s | Strafes while shooting, backs off from chasers, draws a new wand when empty |
  | Skilled | 0.18 s | ±1.5° | 480°/s | Prioritises closest threat, kites, leads moving targets |

- Navigation via a short **per-level waypoint list** (start → switch → exit), stored as a
  debug resource next to each level; the bot fights whatever it meets on the way.
- Runner: `tools/run_bot_matches.sh <scene> <profile> <runs>` launches headless Godot with
  seeded randomness and collects the telemetry files.
- Bot code lives under `scripts/debug/` and is only instantiated when the `--bot` arg is
  present — it never loads in a normal play session.

## Part C — Enemy combat AI changes (starting hypothesis; data decides the final values)

All new knobs are `EnemyData` fields (additive, default 0 = old behaviour off), tuned in
`melee_chaser.tres` / `ranged_caster.tres`.

**Melee chaser — commit to attacks**
- New `MeleeAttackState`: after orbiting for a short random time
  (`orbit_time_min/max`), the chaser **lunges** in (`lunge_speed`), plays a brief
  **wind-up** (`attack_windup`, the readable "tell" a player can dodge), then deals damage
  if the player is within `melee_range`; then a short recovery back to orbit.
- Orbit radius shrinks to ~3 m so lunges are short and frequent.
- Contact damage keeps working, but repeats on cooldown while the player stays in contact
  (overlap check, not just `body_entered`).

**Ranged caster — fight first, hide sometimes**
- Flee only when it matters: HP below `flee_health_fraction` **or** hit twice within a short
  window — and never more often than `flee_cooldown`.
- Cap each flee at `flee_max_time`, then return even if still visible.
- After hiding, **peek**: move to regain line of sight instead of waiting in place.
- In its distance band, **side-step** (`strafe_speed`) while firing instead of standing still.

## Difficulty targets (acceptance criteria — please confirm or adjust)

Measured over ≥ 20 bot runs per profile on `level_01` and `debug_combat_arena`.

| Metric | Target |
|---|---|
| **Average** bot win rate | **60–85 %** |
| Average bot median HP at win | 25–60 % |
| **Skilled** bot win rate | ≥ 95 % (beatable) |
| **Novice** bot win rate | ≥ 25 % (not hopeless) |
| Chaser: engagements that land ≥ 1 hit | ≥ 70 % |
| Chaser: median time from engage → first hit | ≤ 6 s |
| Caster: share of combat time spent fleeing | ≤ 25 % |
| Caster: share of combat time with LOS on target | ≥ 50 % |

Baseline numbers (current AI) are recorded first, so every change is compared against them.

## Steps

1. **Baseline tooling** — telemetry recorder + EventBus signals + analysis script (TDD for
   the recorder's pure helpers and the analyser).
2. **Bot** — `BotPilot`, three profiles, level waypoints, runner script. Validate that the
   *skilled* bot can clear the level with enemies disabled (sanity check), then record
   **baseline** metrics against the current AI.
3. **Chaser** — `MeleeAttackState` + contact-damage fix, GUT tests for the pure maths,
   re-measure.
4. **Caster** — flee gating, peek, side-step, tests, re-measure.
5. **Iterate on `.tres` values** until all targets are met; record each iteration's
   numbers in a results table in this plan.
6. **Human check** — you play `level_01` with `--telemetry` once or twice; I compare your
   run against the bot numbers. The bot is a proxy for a real player, not a replacement.
7. Update `README.md` (telemetry/bot usage), `docs/DEV_SETUP.md`, this plan's status and
   results.

## Out of scope

New enemy types, new spells, navmesh pathfinding, art/animation for the wind-up tell
(placeholder: sprite tint flash), difficulty settings menu.

## Architectural decisions (recorded in ADR-0030)

- A **debug-only telemetry autoload** (`CombatTelemetry`) dormant unless enabled.
- A **bot-playtest harness** that drives the player through input actions, used as the
  project's way to measure difficulty.
- New **EventBus signals** for enemy actions/state changes.
- New data resource schema: **`BotProfile`**.

## Results

Measured with `tools/run_bot_matches.sh` (headless, seeded): 20 runs per cell for the
baseline, 30 for the final tuning. "Arena" is `debug_combat_arena` (6 enemies, open
floor, win = all dead); "L01" is `level_01` via `main.tscn` (2 enemies, win = exit).

### Bugs found by the telemetry (fixed as part of this plan)

1. **Casters shot themselves.** Enemies with a `spell` spawned the *player's* projectile
   scene (layer 8 / mask 5 = world + enemies). The bolt spawned inside the caster's own
   capsule, so every shot hit the caster for 10 (of 30 HP) and triggered a flee. It also
   meant caster bolts could never hit the player (mask 5 excludes the player layer).
   Fix: `Projectile.spawn` takes optional layer/mask overrides; enemies pass their cast
   layers. *This was the main reason casters "focused on hiding".*
2. **Enemies aimed at the player's feet.** The player's origin is on the floor (capsule
   offset 0.9 m up), so enemy shots and sight lines targeted the floor. Fix:
   `Enemy.body_center()` for aiming, LOS and perception.
3. **Chasers never landed a hit** (orbit 4.8–6 m vs. a 0.6 m `body_entered`-only
   hitbox). Fix: the attack cycle below, plus repeating contact damage.
4. **Enemies walked off ledges** while strafing or fleeing (the arena has open edges),
   where they fell forever and could not be killed — every baseline arena "loss" was a
   timeout caused by this. Fix: a ledge guard before `move_and_slide`.

### AI changes

Final values (after the human-playtest easing, iteration 7):

- **Chaser:** orbit 3.5 m for 0.6–1.4 s → 0.5 s red wind-up tell → 9 m/s lunge (≤ 0.55 s)
  in a direction **locked when the lunge starts** (side-stepping during the tell dodges
  it) → strike if within 1.6 m → 0.6 s recovery. At most **one chaser attacks a target at
  a time** (`max_simultaneous_attackers`, a classic "attack slot" fairness rule; others
  keep circling). Faster than the player (5.5 vs 5 m/s). 55 HP, 12 damage.
- **Caster:** holds 7 m; side-steps inside its distance band; peeks to regain line of
  sight instead of waiting behind cover; leads moving targets a little (`aim_lead = 0.2`);
  fires every 2 s; flees only at ≤ 35 % HP or after 3 hits in 1.5 s, at most once per
  8 s, for ≤ 2.5 s. 40 HP.

### Baseline → final

| Metric | Arena avg | Arena novice | Arena skilled | L01 avg | L01 novice | L01 skilled |
|---|---|---|---|---|---|---|
| Win rate | 0.60 → 0.60 | 0.40 → 0.03 | 0.75 → 0.73 | 1.00 → 1.00 | 1.00 → 0.93 | 1.00 → 1.00 |
| Median HP left at win | 1.00 → 0.84 | 1.00 → 0.38 | 1.00 → 0.90 | 1.00 → **0.64** | 1.00 → 0.48 | 1.00 → 0.90 |
| Player dmg / run (melee + ranged) | 0 → 60 | 0 → 106 | 0 → 48 | 0 → 30 | 0 → 52 | 0 → 15 |
| Chaser engagements with a hit | 0 → **0.56** | 0 → 0.92 | 0 → 0.30 | 0 → **0.73** | 0 → 0.90 | 0 → 0.40 |
| Chaser median s to first hit | — → **4.8** | — → 3.9 | — → 3.9 | — → **2.1** | — → 2.0 | — → 2.0 |
| Caster time fleeing | 0.06 → **0.08** | 0.09 → 0.03 | 0.12 → 0.08 | 0.06 → **0.09** | 0.10 → 0.12 | 0.28 → 0.11 |
| Caster time with LOS | 0.73 → **1.00** | 0.50 → 0.98 | 0.66 → 1.00 | 0.86 → **0.78** | 1.00 → 0.96 | 0.84 → 0.93 |

(Baseline arena wins/losses are not comparable: baseline "losses" were all timeouts
from enemies falling off the map, with the player at full health.)

Intermediate iterations (`iter1`…`iter4`) tuned chaser speed/HP/damage, orbit time,
caster lead and fire rate; the attack-slot rule (iter5) removed the arena's "three
chasers lunge at once" deaths, which allowed raising per-hit damage.

### Human playtest and easing (iterations 6–7)

The human played three runs (from the editor, so `game.log` rather than telemetry) at
iteration 5: **1 win in 3**. Both losses started with an Ice Cone. **17 of 17 lunges
landed**, against 58–86 % for the bots. The lunge re-aimed at the player every frame
(homing), so the wind-up could not be dodged. The bot numbers were therefore optimistic.

Changes:
- The lunge direction locks at lunge start.
- Wind-up 0.35 → 0.5 s, lunge 10 → 9 m/s, chaser damage 16 → 12, chaser HP 60 → 55.
- Casters (the main threat to Ice Cone users, whose range is 6 m): preferred distance
  8 → 7 m, lead 0.5 → 0.2, fire interval 1.6 → 2.0 s.

| Iteration 7 | Arena avg | Arena novice | Arena skilled | L01 avg | L01 novice | L01 skilled |
|---|---|---|---|---|---|---|
| Win rate | **0.80** | 0.17 | **0.97** | 1.00 | 0.97 | 1.00 |
| Wins by start wand (Firebolt / Ice Cone / Lightning) | 13/13 · 4/9 · 7/8 | 1/13 · 1/9 · 3/8 | 13/13 · 9/9 · 7/8 | all won | 6/6 · 13/14 · 10/10 | all won |
| Median HP left at win | 0.70 | 0.14 | 0.80 | 0.85 | 0.68 | 0.90 |
| Player dmg / run (melee + ranged) | 49 | 101 | 29 | 16 | 41 | 10 |
| Caster time fleeing / with LOS | 0.07 / 1.00 | 0.07 / 0.99 | 0.09 / 1.00 | 0.10 / 0.76 | 0.10 / 0.94 | 0.13 / 0.90 |

The analyser now reports `wins_by_start_wand`, so weapon luck is visible in every batch.

### Wand luck dominates the arena (iteration 5, before easing)

Arena win rate by the run's starting wand (final tuning, 30 runs per profile):

| Starting wand | Novice | Average | Skilled |
|---|---|---|---|
| Lightning or Firebolt | 1/21 | **16/21 (76 %)** | **18/21 (86 %)** |
| Ice Cone | 0/9 | 2/9 | 4/9 |

With a projectile wand the average bot sits inside the 60–85 % band. Most remaining
losses come from the Ice Cone start (see open decision 2) or a spent wand while the bag
is on its 30 s cooldown.

### Targets status and open decisions

- Met: chaser hit rate and time-to-first-hit on L01; caster flee share ≤ 25 % and LOS
  ≥ 50 % everywhere; arena average win rate 60 % (in band).
- Not met, and not reachable by enemy tuning alone:
  1. **L01 has only two enemies.** Average bot wins 100 % (median 64 % HP left). Making
     two enemies kill an average player 15–40 % of the time would make the six-enemy
     arena unwinnable. Raising L01's win-rate challenge is a level-design change
     (more/placed enemies) — the human's call.
  2. **Ice Cone hit-test bug (player spell)** — fixed in [plans/ice-cone-hit-test-fix.md](ice-cone-hit-test-fix.md) (Ice Cone-start wins for the average bot on level_01: 2/14 → 14/14). The player's cone sprays from 0.45 m below
     the eye, tilted 18° down, but hits only count when the target's *centre* is inside
     the 20° half-angle. Aimed normally at an enemy 2–3 m away, the beam passes visibly
     through it and deals no damage. The bot compensates (aims the cone axis), a human
     won't. Needs its own bug-fix plan (out of this plan's scope).
  3. **Novice (≥ 25 %) and skilled (≥ 95 %) arena targets** are missed (3 %, 73 %); six
     simultaneous enemies plus wand luck. Either accept the arena as a stress test or
     revisit wand economy.
