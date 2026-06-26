# Leveled & Tagged Logging + EventBus Tracing

> Decision of record: [ADR-0026](../adr/0026-leveled-tagged-logging-and-event-bus-tracing.md).
> Status: **Implemented**.

## Context

The `Log` autoload writes flat, same-weight timestamped lines and most `EventBus` events
are never logged. This plan enriches the existing logger with severity levels, a category
field, native debugger routing, and centralized EventBus tracing — without a big-bang
rewrite of the 43 existing `Log.write(...)` call sites. See ADR-0026 for the rationale and
the research that backs it (Godot 4.6.3; threaded/async logging and addons rejected).

## Scope

In scope: extending `scripts/autoload/logger.gd`; one new central EventBus listener; tests.
Out of scope: in-game console/overlay (future ADR), migrating all call sites in one pass.

## Design (to build)

### 1. Levels + category in `logger.gd`

- Add `enum Level { DEBUG, INFO, WARN, ERROR }` and `var min_level: Level = Level.DEBUG`.
- Add methods:
  - `debug(category: String, message: String) -> void`
  - `info(category: String, message: String) -> void`
  - `warn(category: String, message: String) -> void`
  - `error(category: String, message: String) -> void`
- A private `_emit(level, category, message)` that:
  1. returns early if `level < min_level`;
  2. formats `line = "[%s][%s][%s] %s" % [time, LEVEL_NAME[level], category, message]`
     (omit the `[category]` segment when `category == ""` to keep `write()` output clean);
  3. for `WARN` → also `push_warning(message)`; for `ERROR` → also `push_error(message)`
     (routes to editor Debugger + error stream that survives crashes);
  4. `print(line)` for DEBUG/INFO; writes + `flush()`es to `game.log` as today (debug only).
- **Backward compatibility:** `func write(message: String) -> void:` becomes
  `_emit(Level.INFO, "", message)` so all existing calls keep working byte-compatibly
  (no `[category]` segment when category is empty).

### 2. Centralized EventBus tracing

- In `Log._ready()` (debug builds only, after the file is opened), connect a handler to
  every `EventBus` signal and log one `INFO` line under category `"Event"`.
- Use small per-signal lambdas (signals carry different arg shapes), e.g.:
  - `enemy_died(enemy)` → `info("Event", "enemy_died: %s" % enemy.name)`
  - `spell_cast(spell)` → `info("Event", "spell_cast: %s" % _res_name(spell))`
  - `faction_engaged(actor, target)` → `info("Event", "faction_engaged: %s -> %s" % [...])`
  - `player_health_changed(cur, max)` → `info("Event", "player_health_changed: %d/%d")`
  - …and the rest (`active_spell_changed`, `held_wand_changed`, `wand_charges_changed`,
    `bag_cooldown_changed`, `spell_fizzled`, `wand_pickup_requested`, `objective_activated`,
    `level_exit_reached`, `player_died`).
- `bag_cooldown_changed` fires continuously — log it at `DEBUG`, not `INFO`, so it doesn't
  flood the default view.
- The listener only *reads* `EventBus`; emitters and `EventBus` itself are untouched.
- Helper `_res_name(r: Resource) -> String` for null-safe resource naming.

### 3. Engine logger (capture engine errors + backtraces into game.log)

- A `CustomLogger extends Logger` implementing `_log_error(function, file, line, code,
  rationale, error_type, script_backtraces)`, registered with `OS.add_logger(...)` in
  `Log._ready` (debug builds).
- **Why:** `game.log` currently only holds lines we explicitly write. Engine errors, null
  accesses, failed `@export` wiring, and stray `push_error`/`push_warning` calls go to
  stdout + the editor Debugger but never into `game.log` — the file the agent reads to
  debug. This hook routes all of them into `game.log` with the originating function/file/
  line and a full GDScript backtrace, so a crash is diagnosable from the log alone.
- Low-risk (~15 lines). If the 4.6.3 API proves fiddly, it can be dropped without touching
  items 1–2.

## Tests (`test/test_logger.gd`, GUT)

The line-formatting and level-filtering logic is pure enough to unit-test:

- `write(msg)` still produces a `[time] msg`-shaped line with **no** `[category]` segment
  (backward-compat regression guard).
- `_emit` respects `min_level`: a `DEBUG` call with `min_level = INFO` produces no output;
  an `INFO` call does.
- Level name + category appear in the formatted line for `debug/info/warn/error`.
- `warn`/`error` invoke `push_warning`/`push_error` (assert via a spy/stub or by asserting
  the formatted line carries the right level token; keep the test non-fragile).
- Level ordering: `DEBUG < INFO < WARN < ERROR`.

> Refactor `_emit` so the **format** step is a pure static helper
> (`Log.format_line(level, category, message, time) -> String`) that tests can call without
> a file or the engine — mirrors how `FallDamage` exposes pure static math (ADR-0025).

EventBus tracing is integration-ish; cover lightly: emit one signal, assert a matching
`game.log` line (or skip if it makes the test fragile — prefer the pure formatter tests).

## Rollout / call-site migration (all 43)

- Land the API + tracing first (fully backward compatible via the `write` alias).
- Then **convert every `Log.write("[Tag] ...")` call site** to the leveled API: extract the
  `[Tag]` into the `category` field and choose the level. The 43 calls span ~15 files
  (`scripts/`, `scenes/`); most are routine `INFO` (e.g. `Log.info("Door", "Opened")`), with
  the two `state_machine.gd` "unknown state" lines becoming `Log.warn("StateMachine", ...)`.
- A few currently embed the category differently (`"DisplayManager: ..."`) — normalize those
  to `Log.info("DisplayManager", "...")`.
- Verify zero `Log.write(` call sites remain (grep) except the alias definition itself, and
  the GUT suite stays green after the sweep.

## As built — note

The engine logger (item 3) re-captures our own `Log.warn`/`Log.error` calls, because those
invoke `push_warning`/`push_error`, which the `OS.add_logger` hook then logs again as
`[ERROR][Engine]` lines (with a backtrace into `logger.gd`). Fixed with a re-entrancy guard:
`Log` sets `_emitting = true` around its own `push_*` calls and the custom `_EngineLogger`
skips while it is set — so our messages are written once (cleanly), and genuine engine
errors are still captured. The custom logger is also guarded behind
`ClassDB.class_exists("Logger")` so it degrades gracefully on pre-4.5 engines.

## Verification

- `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit` → all green
  (existing 223 + new logger tests).
- Manual: run the debug arena, fight, and confirm `logs/game.log` shows an ordered
  `[INFO][Event] ...` trace of casts, hits, deaths, wand swaps, and the level-exit/win path;
  confirm a forced `Log.warn`/`error` shows in the editor **Debugger → Errors** tab.

## Steps

1. Extend `logger.gd`: enum, `min_level`, pure `format_line`, `_emit`, four level methods,
   `write` alias.
2. Add the central EventBus listener in `Log._ready` (debug-only).
3. Add the engine `CustomLogger` via `OS.add_logger` (debug-only).
4. Write `test/test_logger.gd` (pure formatter + level filtering + backward-compat guard).
5. Convert **all 43** `Log.write(...)` call sites to the leveled API (the two
   `state_machine.gd` cases → `Log.warn`); grep to confirm none remain.
6. Run the GUT suite; manual playtest the event trace + a forced warn/error in the
   editor Debugger + an intentional engine error landing in `game.log` with a backtrace.
7. Flip ADR-0026 → Accepted and this plan → Implemented; update `docs/INDEX.md`.
