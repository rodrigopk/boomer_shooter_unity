# ADR-0014: Objective + interaction + win/lose loop

- **Status:** Accepted
- **Date:** 2026-06-06

## Context

Week 3 must deliver a traversable level where "the objective gates progress" (MVP_TIMELINE.md). The game needs: (1) a way for the player to interact with something in the world, (2) a switch that gates the exit, and (3) win and lose states so the loop is closeable. GAME_DESIGN.md locks the MVP objective to a switch (no inventory, no key pickup).

The interaction and objective systems are genuinely new structure — they introduce a new input action, new scripts, and new cross-system signals. That justifies an ADR over the existing patterns.

## Decision

**Interaction input:** add an `interact` input action (default key: E) to `project.godot`.

**ObjectiveSwitch (`scripts/objective_switch.gd`):** an `Area3D`-based script that tracks whether the player body is inside its trigger (`body_entered`/`body_exited`). On `_unhandled_input` → `interact` action while in range, it flips once (idempotent `_activated` bool), emits `EventBus.objective_activated()`, and logs. The switch owns the input handling so `player.gd` stays a movement controller only (consistent with ADR-0012).

**Door (`scripts/door.gd`):** listens to `EventBus.objective_activated` and "opens" — for the MVP this means disabling its collision and/or hiding it. The visual implementation (CSG geometry) is the human's editor task. The door also arms the `LevelExit`.

**LevelExit (`scripts/level_exit.gd`):** an `Area3D`; when armed (by the door) and the player enters, emits `EventBus.level_exit_reached()`. Using a script (rather than a bare Area3D signal) makes it unit-testable and gives it an explicit "armed" state so the exit is unreachable before the switch.

**Win/lose in `game_state.gd`:** adds `enum RunState { PLAYING, WON, LOST }` and `var run_state`. Subscribes to `EventBus.level_exit_reached` (→ WON). Wires the player's `Health.died` signal inside `connect_to_player_health` (→ emits `EventBus.player_died`, sets LOST). Win/lose *presentation* (title card, restart prompt) is deferred to Week 4; for Week 3 "done when," setting state + logging is sufficient.

**New EventBus signals:** `objective_activated()`, `level_exit_reached()`, `player_died()` — all already named in ARCHITECTURE.md lines 108–110, confirming pre-architectural blessing under ADR-0002.

**No generic Interactable base class** for the MVP: there is exactly one switch. Abstracting over a single concrete case is speculative generality; add the base class if and when a second interactable type appears.

## Alternatives considered

- **Player-owned interact logic (raycast from camera)** — more traditional FPS "use" mechanic; rejected for MVP because a proximity Area3D is simpler to implement, test, and tune without needing to configure ray lengths and collision masks. Could be adopted later if the design calls for precise line-of-sight interaction.
- **Generic `Interactable` interface / base script** — premature abstraction with only one concrete switch in scope. Rejected under "no new mechanics after Week 2."
- **Key + door (inventory item)** — MVP_TIMELINE.md says "key/door or switch"; GAME_DESIGN.md locks to the switch. Inventory would require a new data/component pattern out of scope. Rejected.
- **Win/lose in a separate scene or autoload** — `game_state` already owns player vitals (ADR-0011); adding run state there is consistent and avoids a new singleton. Rejected the alternative.

## Consequences

- **Benefit:** Clean separation — switch script, door script, exit script each have one responsibility and are independently testable.
- **Benefit:** The EventBus signals (`objective_activated`, `level_exit_reached`, `player_died`) are the stable interface; future interactables, multi-part objectives, or a proper game-over screen all consume the same signals without changing the scripts that emit them.
- **Downside:** No raycast interaction means the player can activate the switch just by standing near it and pressing E — no line-of-sight requirement. Acceptable for the MVP; proximity range is tunable via the Area3D's collision shape size.
- **Future impact:** Adding a second interactable type (lever, chest, NPC) would prompt a small `interactable.gd` base script and a refactor of `objective_switch.gd` to extend it — a well-contained future change.
