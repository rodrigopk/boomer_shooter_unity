# ADR-0030: Combat telemetry and bot playtests for measuring difficulty

- **Status:** Accepted
- **Date:** 2026-12-03

## Context

Enemy AI was judged "not challenging" by feel: chasers orbit without ever hitting and
casters spend most of a fight fleeing. Changing AI by feel alone is slow and unreliable,
and the agent can't play the game with a mouse and keyboard in a useful way. We need to:

- record what enemies actually do in a fight (movement, AI state, attacks, damage);
- generate many fights cheaply so a difficulty change can be measured, not guessed;
- keep the shipped game unaffected (no cost, no behaviour change) when this tooling is off.

The text log (ADR-0026) is human-readable but unstructured, and only captures discrete
events, not continuous movement.

## Decision

We will add three debug-only pieces, all dormant unless explicitly enabled:

1. **`CombatTelemetry` autoload.** Enabled by the `--telemetry` user command-line argument
   (`godot ... -- --telemetry`) or by the bot. When enabled it samples every enemy and the
   player at 10 Hz (position, velocity, HP, AI state, target distance, line-of-sight) and
   records discrete events, writing one JSON-Lines file per run to
   `boomer-shooter-game/logs/telemetry/` (gitignored). When disabled it does nothing per
   frame. It is a no-op in release builds.
2. **New `EventBus` signals** `enemy_attacked(enemy, kind)` and
   `enemy_state_changed(enemy, from, to)`. Enemies announce what they do; the recorder
   listens (ADR-0002). It never reaches into enemy internals.
3. **Bot playtester.** A `BotPilot` node, created only when the `--bot` argument is
   present, drives the real `Player` through the same input actions a human uses. Its skill
   is set by a `BotProfile` resource (reaction time, aim error, turn rate, tactics). Levels
   provide a waypoint list for it. A shell runner plays a scene headless many times, and a
   stdlib-only Python script (`tools/analyze_telemetry.py`) turns the runs into metrics.

Difficulty targets are expressed as metrics on these runs (e.g. average-profile win rate)
and recorded in the plan that changes the AI.

## Alternatives considered

- **Extend the `Log` text log only** — no continuous position/state data, and parsing
  free-form text for metrics is fragile.
- **Agent plays through OS mouse/keyboard automation** — real time only, slow, and noisy;
  far too few runs to measure a win rate.
- **Bot that calls player/spell methods directly** — faster to write, but bypasses the
  input path, so it would not catch input-handling issues and would not play like a person.
- **Recorder polling enemy internals instead of new signals** — couples debug tooling to
  enemy implementation details, against ADR-0002.

## Consequences

- AI and balance changes can be checked against numbers, with a recorded baseline.
- Human playthroughs can be recorded with the same flag and compared against bot runs.
- The bot is a proxy: a scripted player is not a real one, so targets must be sanity-checked
  with a human playtest. Bot tactics will need upkeep when levels or mechanics change, and
  each level that should be bot-tested needs a waypoint list.
- One more autoload and two more `EventBus` signals to maintain. Telemetry files can be
  large if left enabled; they live in the gitignored `logs/` folder.
