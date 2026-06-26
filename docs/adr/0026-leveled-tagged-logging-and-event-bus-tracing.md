# ADR-0026: Leveled & tagged logging with EventBus tracing

- **Status:** Accepted
- **Date:** 2026-06-26

## Context

The `Log` autoload (`scripts/autoload/logger.gd`) writes timestamped lines to both the
Output panel and `logs/game.log` (debug-only, truncated each run, flushed every write).
It has served us well as plumbing, but for debugging real-time combat and the new
faction AI (ADR-0024) it has three gaps:

- **No severity.** Every line is the same weight, so a routine "projectile launched" and
  a genuine "unknown state — ignored" read identically. There is no way to quiet the noise
  to see only what matters, and nothing routes warnings/errors to Godot's **Debugger →
  Errors** panel, where engine errors already surface.
- **Ad-hoc categories.** 43 call sites manually prefix a tag, but inconsistently —
  `"[Door] Opened"`, `"[Health] %s died"`, but also `"DisplayManager: ..."`. The tag is a
  convention living in format strings, not a field, so it cannot be filtered on.
- **Events aren't traced.** The `EventBus` (ADR-0002) carries the most debugging-relevant
  facts in the game — `enemy_died`, `spell_cast`, `faction_engaged`, `held_wand_changed`,
  `player_died`, `level_exit_reached`, etc. — yet most are never logged. Reconstructing
  "what happened in that fight" means reading scattered manual `Log.write` calls that each
  author remembered to add.

Forces and constraints:

- **Engine version.** We are on Godot 4.6.3, so the `Logger` base class (4.5+) and
  `OS.add_logger()` are available — an engine-level hook that captures *all* errors
  (including engine and `push_error` calls) with the originating function/file/line and a
  full GDScript backtrace.
- **Research findings (verified).** Adversarial verification (deep-research, 2026-06-26)
  confirmed: autoload singletons are the right global home; `push_warning`/`push_error`
  route to the editor Debugger natively; the error stream always flushes (even in release)
  while stdout does not. It *refuted* threaded/async logging (no benefit at our scale) and
  compile-time code exclusion (GDScript has no preprocessor — use `OS.is_debug_build()`).
- **Project principles.** Statically-typed GDScript (ADR-0005), decoupling via signals and
  the `event_bus` (ADR-0002), small single-responsibility scripts, TDD with GUT (ADR-0007),
  and MVP scope discipline — this is enriching existing plumbing, not a new system.
- **Backward compatibility.** 43 existing `Log.write(...)` calls must keep working; we will
  not do a risky big-bang rewrite of every call site.

## Decision

We will extend the `Log` autoload with **severity levels** and a **category field**, route
warnings/errors through Godot's native debugger stream, and add **centralized EventBus
tracing** so every cross-system event is logged in one place with zero per-emit boilerplate.

1. **Levels.** Introduce an ordered enum `Log.Level { DEBUG, INFO, WARN, ERROR }` and
   convenience methods `Log.debug(category, message)`, `Log.info(...)`, `Log.warn(...)`,
   `Log.error(...)`. A single runtime threshold `Log.min_level` (default `DEBUG` in debug
   builds) filters output below it. We adopt **four** levels, not the native plugin's five —
   no `FATAL`/crash level (a logger that kills the game is a trap for a solo project), and
   no `TRACE` (the `1-2`-refuted six-level hierarchy is over-engineering at our scale).

2. **Category as a field, not a prefix.** Each call takes an explicit `category: String`
   (e.g. `"Combat"`, `"AI"`, `"Wand"`). The logger formats the line as
   `[HH:MM:SS][LEVEL][Category] message`. This formalizes the existing ad-hoc `[Tag]`
   convention into a real field that future filtering can key on.

3. **Native debugger routing.** `warn` calls `push_warning()` and `error` calls
   `push_error()` in addition to the file/stdout line, so they appear in the editor's
   **Debugger → Errors** tab and (being on the error stream) survive a crash even in
   release. `debug`/`info` use `print` as today.

4. **Backward compatibility + full migration.** `Log.write(message)` is kept as a thin alias
   for `Log.info("", message)` so nothing breaks mid-migration. We then **convert all 43
   existing call sites** to the leveled API (`Log.info("Door", "Opened")` etc.) as part of
   this work — extracting the hand-written `[Tag]` prefix into the `category` field and
   picking the right level (the two `state_machine.gd` "unknown state" lines become `WARN`).
   The `write` alias remains afterward as a convenience, but the codebase ends with a single
   consistent style.

5. **Centralized EventBus tracing.** A new `Log` responsibility: on `_ready`, in debug
   builds, connect to every `EventBus` signal and emit one `INFO`/`Event`-category line per
   emission (e.g. `[INFO][Event] enemy_died: Skeleton`). This lives entirely in the logging
   layer — `EventBus` and its emitters are untouched, no new signals, no circular
   dependency (the logger only *listens*). This gives a complete, ordered event trace for
   free and is the single highest-leverage change for "what happened in that fight?".

6. **Engine-level logger.** We register a custom `Logger` subclass via `OS.add_logger()`.
   **Why this matters:** today `game.log` only contains lines we *explicitly* write — engine
   errors (e.g. "Invalid access to property on null instance", failed `@export` wiring,
   physics warnings) and any `push_error`/`push_warning` go to stdout and the editor
   Debugger but **never reach `game.log`**, the file the agent reads to debug. A custom
   logger captures all of those into `game.log` too, each with the originating function,
   file, line, and a full GDScript **backtrace** (call stack). So a crash can be diagnosed
   from the log file alone. It is ~15 lines and low-risk; if the API proves fiddly in 4.6.3
   it can be dropped without affecting items 1–5.

We will **not** add a third-party logging addon (KLogger, LogDuck, albinaask/Log). Our
needs are met by ~40 lines on top of the existing autoload, and an addon is an external
dependency (an ADR-worthy cost) that we would have to wire to our `EventBus` anyway. An
in-game debug console/overlay (e.g. GDConsole) is explicitly **out of scope** here and left
as a possible future ADR.

## Alternatives considered

- **Adopt a community addon (KLogger / LogDuck / albinaask Log).** Rejected: adds an
  external dependency for functionality we can express in a few lines, and none of them
  trace our `EventBus` out of the box. LogDuck's debugger routing and KLogger's format
  fields are nice, but we replicate the parts we want (`push_*`, `[LVL][CAT]` format)
  without the dependency.
- **Five/six levels with a `FATAL` crash level.** Rejected: a deliberate crash level is a
  footgun for a solo MVP, and the six-level `TRACE…ERROR` hierarchy was only weakly
  supported (1-2) in research — more knobs than a small project benefits from.
- **Keep `[Tag]` as a format-string convention.** Rejected: it is already drifting
  (`[Door]` vs `DisplayManager:`), and a string baked into the message can never be
  filtered or colored. A real field costs one parameter.
- **Log each event at its emit site instead of centrally.** Rejected: that is exactly the
  scattered, easy-to-forget situation we have now. One central listener guarantees complete
  coverage and keeps emitters clean.
- **Threaded / async / buffered file writes.** Rejected: refuted by research (no measurable
  benefit at our scale) and adds thread-safety risk. Synchronous flush-every-write stays.
- **Compile-time stripping of debug logs.** Not possible in GDScript (no preprocessor); the
  existing `OS.is_debug_build()` guard plus the `min_level` threshold is the idiomatic
  equivalent.

## Consequences

- **Benefit:** a single connect-to-EventBus block yields a complete, ordered trace of every
  cross-system event — the biggest debugging win for combat/AI, with no per-emit code and
  no changes to emitters.
- **Benefit:** severity + category make logs filterable and let real problems (`WARN`/
  `ERROR`) surface in the editor Debugger and survive crashes, instead of blending into a
  flat stream.
- **Benefit:** no new dependency, no new autoload — purely an extension of existing plumbing
  that the whole codebase already calls.
- **Neutral:** `Log` gains a second responsibility (event tracing) alongside writing lines.
  We accept this — it is the natural owner, and the listener is small and self-contained.
- **Downside:** the central listener must be updated when a new `EventBus` signal is added
  (or it won't be traced). Mitigated by keeping the connection list next to the signal
  definitions in spirit, and by it being a one-line add per signal.
- **Downside:** more log volume by default (every event logged). Mitigated by the
  `min_level` threshold and by event tracing being debug-build-only.
- **Downside:** converting all 43 call sites is extra churn in this change (touching ~15
  files), but it leaves a single consistent style rather than a half-migrated mix; the
  `write` alias guarantees nothing breaks if a call is missed.

---

> **Status values:** `Proposed` · `Accepted` · `Rejected` ·
> `Superseded by ADR-XXXX` · `Deprecated`.
> Once an ADR is `Accepted`, its body is immutable — the only edit allowed is
> updating the Status line. To reverse a decision, write a new ADR.
