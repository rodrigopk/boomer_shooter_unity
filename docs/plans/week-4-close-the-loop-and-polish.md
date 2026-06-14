# Week 4 — Close the Loop + Polish

> Status: **Implemented** · canonical plan (mirrors the approved Claude Code plan).
> ADRs: [0015](../adr/0015-win-lose-presentation-scene-flow-and-restart.md),
> [0016](../adr/0016-audio-manager-autoload-and-sound-stubs.md),
> [0017](../adr/0017-retro-environment-and-fog-resource.md) (all Accepted).

## Context

Weeks 1–3 delivered the full mechanical core: retro render pipeline, FPS controller,
projectile/spell combat (Firebolt + Lightning), two enemies (Melee Chaser + Ranged
Caster), health/mana, the objective→door→exit chain, the HUD, and the win/lose **state
machine** (`GameState.run_state` = `PLAYING/WON/LOST`). Week 3 is committed and
Implemented; all tests pass.

What's missing is everything that makes it *feel* like a finished, replayable game. Per
`MVP_TIMELINE.md`, Week 4 is **"Win/lose states, level entry/exit, sound stubs, retro
polish (fog, palette feel), playtest and fix, package the Mac build."** ADR-0014 deferred
win/lose *presentation* and restart to Week 4.

**Hard rule:** no new *mechanics* — Week 4 assembles, presents, and polishes existing
systems only.

**Outcome / "Done when":** a full playthrough — **Title → Start → play → win or lose →
back to Title → replay** — works in a packaged macOS build, with sound stubs firing and a
retro-fogged atmosphere.

### Decisions (confirmed; all ADR-backed)

1. **Scene flow + win/lose (ADR-0015):** a new **TitleScreen** scene is the boot scene;
   Start → level (`main.tscn`). On win/lose a **GameOverOverlay** CanvasLayer shows the
   outcome, pauses, frees the mouse; its action **returns to Title** after
   `GameState.reset()` (autoloads persist across scene changes).
2. **Audio (ADR-0016):** a new **AudioManager autoload** subscribes to **existing EventBus
   signals only**; stubs are silent, hook points real.
3. **Retro polish (ADR-0017):** a committed **`retro_environment.tres`** (subtle fog +
   muted ambient, no pixel-blurring post-FX) plus a DirectionalLight; human wires a
   `WorldEnvironment`.

## TEXT changes (agent-owned, TDD-first) — COMPLETE

- **Group 1 — `GameState.reset()`**: `run_state=PLAYING`, `current_mana=max_mana`,
  `_mana_regen_accum=0.0`; no health touch, no signal emit. (`test_game_state.gd` +4)
- **Group 4 — AudioManager** (`scripts/autoload/audio_manager.gd`): subscribes to
  `enemy_died`, `player_died`, `objective_activated`, `level_exit_reached`,
  `player_health_changed` (hit cue on decrease via `_last_health`). Registered in
  `project.godot [autoload]`. (`test_audio_manager.gd` +8)
- **Group 2 — GameOverOverlay** (`scenes/ui/game_over_overlay.gd`): CanvasLayer,
  `PROCESS_MODE_ALWAYS`; reacts to `player_died`/`level_exit_reached`; `_show` is
  idempotent and side effects are guarded by `is_inside_tree()`; confirm → `_return_to_title`
  (unpause + `GameState.reset()` + `change_scene_to_file(title)`). (`test_game_over_overlay.gd` +6)
- **Group 3 — TitleScreen** (`scenes/ui/title_screen.gd`): mouse visible on ready; Start /
  `ui_accept` → `change_scene_to_file(main.tscn)`. (`test_title_screen.gd` +2)
- **Group 5 — `resources/environment/retro_environment.tres`**: fog on, muted ambient, no
  glow/adjust. (`test_retro_environment.gd` +3)

Suite: **81/81 green**.

## EDITOR handoffs (human, committed `docs/tutorials/*.html`) — AUTHORED

1. `build-title-screen.html` — title scene + set Run/Main Scene.
2. `build-game-over-overlay.html` — overlay scene (exact path
   `Control/PanelContainer/VBoxContainer/OutcomeLabel`, `process_mode=Always`), instance in `main.tscn`.
3. `add-world-environment-and-fog.html` — WorldEnvironment + `retro_environment.tres` + DirectionalLight.
4. `package-and-playtest-mac-build.html` — export the macOS `.app`; Gatekeeper note; full playtest checklist.

## Verification

- **Automated (GUT):** full suite green after each group (81 total).
- **Manual end-to-end (in the packaged `.app`):** Title → Start → cast/kill → take damage
  from both enemies → switch/door/exit → **WIN** overlay → Title → replay fresh → die →
  **GAME OVER** overlay → Title. Fog atmospheric, enemies visible at range, pixels sharp.

### Risks
- Autoload persistence across scene change → `GameState.reset()` before returning to title.
- Overlay frozen by `paused` → `PROCESS_MODE_ALWAYS`.
- Mouse left captured → overlay sets `MOUSE_MODE_VISIBLE`; title re-asserts visible.
- Fog blurring pixels → conservative density, no post-FX.
- Gatekeeper friction (ad-hoc sign) → documented right-click→Open (ADR-0006).
