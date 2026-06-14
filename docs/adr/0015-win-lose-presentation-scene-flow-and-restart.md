# ADR-0015: Win/lose presentation, scene flow & restart loop

- **Status:** Accepted
- **Date:** 2026-06-12

## Context

Week 3 (ADR-0014) delivered the win/lose **state machine** — `GameState.run_state`
becomes `WON` on `EventBus.level_exit_reached` and `LOST` on `EventBus.player_died` —
but explicitly **deferred the presentation and restart to Week 4**. Today the game
boots straight into the playable level (`main.tscn`), the run state changes silently
(only a `Log.write` breadcrumb), and there is no way to replay without quitting and
relaunching. Week 4's "Done when" requires a full, replayable loop:
**Title → play → win/lose → replay**.

Three forces shape the decision:

1. **No new mechanics (post-Week-2 scope rule).** What we add is presentation and
   scene-flow, not gameplay.
2. **Autoloads persist across scene changes.** `Log`, `DisplayManager`, `EventBus`,
   and `GameState` survive `change_scene_to_file`. So `GameState` carries `run_state`,
   mana, and the regen accumulator into the next run unless we explicitly clear them.
3. **Decoupling via signals (ADR-0002) and `GameState` as vitals authority
   (ADR-0011).** Presentation must consume the existing EventBus signals rather than
   reach into the player or enemies, and run-state reset belongs on `GameState`.

## Decision

We will close the loop with a **Title → Level → Game-over → Title** flow:

- **TitleScreen (`scenes/ui/title_screen.tscn` + `title_screen.gd`).** A new scene set
  as the project's **Run/Main Scene** (replacing `main.tscn` as the boot scene). On
  `_ready` it makes the cursor visible (`Input.mouse_mode = VISIBLE`). On Start
  (button press or `ui_accept`) it calls `change_scene_to_file("res://scenes/main.tscn")`.
  `main.tscn` keeps its current role as the **gameplay/level** scene.

- **GameOverOverlay (`scenes/ui/game_over_overlay.tscn` + `game_over_overlay.gd`).** A
  `CanvasLayer` instanced in `main.tscn` as a sibling of `Hud`, hidden until a
  terminal signal fires. Its `process_mode` is `PROCESS_MODE_ALWAYS` so it keeps
  running while the tree is paused. It subscribes to `EventBus.player_died`
  (→ "GAME OVER") and `EventBus.level_exit_reached` (→ "YOU WIN!"). On show it sets
  `get_tree().paused = true`, releases the mouse (`Input.mouse_mode = VISIBLE`), and is
  idempotent (only the first terminal event presents). Confirming (`ui_accept`) calls a
  `_return_to_title()` that unpauses, calls `GameState.reset()`, and
  `change_scene_to_file("res://scenes/ui/title_screen.tscn")`.

- **`GameState.reset()`.** A new method that restores a fresh run: `run_state =
  PLAYING`, `current_mana = max_mana`, `_mana_regen_accum = 0.0`. It does **not** touch
  `current/max_health` (re-established by `connect_to_player_health()` when the fresh
  level loads) and does **not** emit signals (the reloaded scene's `_ready` seeds the
  HUD, per the existing race-safe pattern in `hud.gd`).

The overlay owns its input and presentation so `player.gd` stays a movement controller
only (consistent with ADR-0012 / ADR-0014). The EventBus signals are unchanged — no new
signals are introduced.

## Alternatives considered

- **Reload the same scene (`reload_current_scene`) instead of returning to a title.**
  Simpler, but the human chose an explicit Title screen for a more finished "level
  entry" feel; returning to the title gives a natural replay hub and a clear entry
  point. Rejected in favor of the title flow.
- **Quit to desktop on game over (no in-session replay).** Considered and initially
  selected, but reconciled with the title-screen decision: returning to the title lets
  the player replay without relaunching, which is the point of having a title. Rejected.
- **Win/lose presentation inside the existing HUD scene.** Folding the overlay into
  `HUD.tscn` couples transient game-over UI with the always-on vitals UI and complicates
  the HUD's `process_mode`. A dedicated overlay scene keeps each UI single-responsibility.
  Rejected.
- **A `SceneManager` autoload to own scene transitions.** Premature for two scenes and
  one transition each way; `change_scene_to_file` from the title/overlay scripts is
  sufficient. Add the manager only if scene flow grows. Rejected as speculative.

## Consequences

- **Benefit:** The loop is fully closeable and replayable in-session, satisfying the
  Week-4 "Done when," while reusing the existing EventBus signals untouched.
- **Benefit:** `GameState.reset()` makes autoload persistence safe and explicit — the
  single place that knows how to clear a run, consistent with `GameState` as the vitals
  authority (ADR-0011). It is unit-testable without a scene tree.
- **Benefit:** Title and overlay are independent, single-responsibility scenes that
  consume signals; future multi-level flow or a pause menu can reuse the same pattern.
- **Downside / accepted cost:** The boot scene changes from `main.tscn` to
  `title_screen.tscn`; anything that assumed the level is the entry point (e.g. quick
  manual launches) now goes through the title. Acceptable and intended.
- **Downside:** `process_mode` and mouse-capture handling are integration concerns not
  covered by unit tests; they are verified in the manual end-to-end playtest.
- **Future impact:** If scene transitions multiply, this ADR's title/overlay scripts are
  the refactor point for a `SceneManager`; the `GameState.reset()` contract stays stable.
