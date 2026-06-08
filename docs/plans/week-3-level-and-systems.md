# Week 3 — Level + Systems

## Context

The MVP is a Hexen-inspired boomer shooter in Godot 4.6 (GDScript, data-driven, signal-decoupled). Weeks 1–2 delivered the retro render pipeline, FPS controller, a CSG test room, the `health.gd` component, the `projectile`/`spell_caster` system (Firebolt), one melee enemy (Chaser), and the `GameState` HP authority.

**Week 3 goal (MVP_TIMELINE.md):** "Build the mini-level blockout, add a switch objective, a second spell, a second enemy type, a mana resource, and the HUD. *Done when:* the level is traversable end-to-end with the objective gating progress, and the HUD shows health + mana."

**Hard constraint:** *no new mechanics after Week 2* — Week 3 only **assembles and tunes** existing systems. Everything below reuses the projectile, health, spell_caster, EnemyData/SpellData, and EventBus patterns.

**Division of labor (CLAUDE.md):** the agent owns all TEXT (`.gd`, `.tres`, safe `project.godot` edits, docs); the human owns the Godot visual editor (`.tscn` wiring, CSG geometry). Editor work is handed off as committed HTML tutorials in `docs/tutorials/` using the shared `_theme.css`.

**Decisions:**
- **ADRs:** draft ADR-0013 (mana model) and ADR-0014 (objective + win/lose loop), note spell-switching under existing ADR-0012, and move still-Proposed ADR-0009–0012 to Accepted.
- **Mana:** slow passive regen (~8/sec) so the level never soft-locks.
- **Spell select:** number keys **1 = Firebolt, 2 = Lightning**, plus an `active_spell_changed` signal so the HUD shows the active spell icon.

Godot project root is `boomer-shooter-game/`; all paths below are relative to it unless under `docs/`.

---

## Architectural decisions (do first — ADRs)

1. **ADR-0013 — Player mana model.** Mana lives as fields in `game_state.gd` (`current_mana`, `max_mana`, `regen_rate`) — **no `Mana` component**. Ratifies ADR-0011's "add mana to game_state without HP refactor."
2. **ADR-0014 — Objective + interaction + win/lose loop.** `interact` input (E) → proximity `objective_switch` emits `EventBus.objective_activated` → `door` opens and arms `level_exit` → `level_exit` Area3D emits `EventBus.level_exit_reached` → `game_state` sets WON. Player `Health.died` → `EventBus.player_died` → LOST. No inventory/key, no generic Interactable (single switch for MVP). Reuses signal-decoupling per ADR-0002.
3. **Spell-switching** rides existing ADR-0012 ("independent add-on to spell_caster.gd") — consequences note added when 0012 moves to Accepted.
4. Bump ADR-0009–0012 Proposed → Accepted; update `docs/INDEX.md` ADR table.

---

## TEXT changes (agent-owned, TDD-first)

### Group 1 — EventBus + GameState (tests first)
- `test/test_game_state.gd` — add: mana spend success/failure, regen clamps to `max_mana`, win on `level_exit_reached`, lose on player death, signal emissions.
- `scripts/autoload/event_bus.gd` — add signals: `player_mana_changed(current, max)`, `active_spell_changed(spell)`, `objective_activated()`, `level_exit_reached()`, `player_died()`.
- `scripts/autoload/game_state.gd` — add `current_mana`/`max_mana`/`regen_rate`; `try_spend_mana(cost) -> bool`; float-accumulated regen in `_process` (clamp to max, emit on change); `enum RunState { PLAYING, WON, LOST }` + `run_state`; subscribe to `EventBus.level_exit_reached` (→ WON) and wire player `Health.died` in `connect_to_player_health` (→ `EventBus.player_died`, LOST); emit initial `player_mana_changed` on load.

### Group 2 — Spell caster: mana gating + selection (tests first)
- `test/test_spell_caster.gd` (new) — mana gating blocks cast and cooldown when insufficient; 1/2 selection changes active spell + emits `active_spell_changed`; 1-element array reproduces existing cast behaviour.
- `scenes/player/spell_caster.gd` — replace `@export var spell: SpellData` with `@export var spells: Array[SpellData]` + `_active_index`; internal `spell` accessor so `_cast()` is unchanged; `GameState.try_spend_mana(spell.mana_cost)` gate; handle `select_spell_1` (1) / `select_spell_2` (2) input.

### Group 3 — Second spell content
- `resources/spells/lightning.tres` (new) — reuses `projectile.tscn`; high `mana_cost`, high `damage`, fast `projectile_speed`, longer `cooldown`.

### Group 4 — Ranged Caster enemy (tests first)
- `test/test_enemy_data.gd` — new field defaults.
- `test/test_enemy.gd` (new) — ranged enemy fires in range + holds distance; melee path unchanged.
- `scripts/data/enemy_data.gd` — add `attack_range`, `preferred_distance`, `attack_cooldown`, `projectile_speed`. (`attack_projectile: PackedScene` already exists, now used.) Content-schema extension under ADR-0004.
- `scenes/enemies/enemy.gd` — data-driven branch: `attack_projectile != null` → keep-distance AI (approach if far, back away if too close, fire on cooldown when within `attack_range`); else existing melee path. Small private fire helper.
- `resources/enemies/ranged_caster.tres` (new) — lower hp, modest speed, large detection range, `attack_projectile = enemy_projectile.tscn`, tuned ranged fields.

### Group 5 — Objective scripts (tests where feasible)
- `scripts/objective_switch.gd` (new, `class_name ObjectiveSwitch`) — Area3D tracks player via `body_entered`/`body_exited`; `_unhandled_input` on `interact` while in range flips once (idempotent guard), emits `EventBus.objective_activated`, logs. + `test/test_objective_switch.gd`.
- `scripts/door.gd` (new) — listens to `EventBus.objective_activated`, opens (toggle collision/visibility). + `test/test_door.gd`.
- `scripts/level_exit.gd` (new) — Area3D; on player `body_entered` (armed after door opens) emits `EventBus.level_exit_reached`.

### Group 6 — HUD script
- `scenes/ui/hud.gd` (new, `extends CanvasLayer`) — in `_ready`: seed from `GameState` to dodge init-ordering races, then subscribe to `EventBus.player_health_changed`, `player_mana_changed`, `active_spell_changed`. Updates two bars/labels + active-spell icon.

### Group 7 — Input map (project.godot)
- Add `interact` (E), `select_spell_1` (1), `select_spell_2` (2) to `[input]`.

### Group 8 — Docs / ADRs
- Draft `docs/adr/0013-*.md`, `docs/adr/0014-*.md`; accept 0009–0012 with spell-switching note on 0012; update `docs/INDEX.md` ADR table + Plans table.

---

## EDITOR handoffs (human, as `docs/tutorials/*.html`)

Follow `build-enemy-scene.html` structure (doctype → `_theme.css` → header + est. time → "Before you start" → numbered steps with exact node types / paths / properties / values → save reminder).

1. **`build-hud-scene.html`** — `scenes/ui/hud.tscn` (CanvasLayer/Control, ProgressBars + Labels for health/mana, spell-icon TextureRect, 640×360 anchors); attach `hud.gd`; add to `main.tscn`. Includes populating SpellCaster `spells` array with `firebolt.tres` + `lightning.tres`.
2. **`build-ranged-caster-and-enemy-projectile.html`** — `enemy_projectile.tscn` (reuses `projectile.gd`; **`collision_layer = 16` (layer 5 enemy_projectile), `collision_mask = 3` (world+player)**; distinct mesh color); place ranged-caster enemy in scene. Emphasize bit-value vs layer-number pitfall.
3. **`build-objective-switch-and-door.html`** — switch (Area3D + mesh + `objective_switch.gd`), door (CSGBox + `door.gd`), `level_exit` (Area3D + `level_exit.gd`); collision layers; place in level.
4. **`build-mini-level-blockout.html`** — full traversable CSG mini-level: connected rooms, lighting, both enemies, switch room, gated exit. (Done last — consumes everything else.)

---

## Build order

Input map (Group 7) first, then:

| Step | Work | Verify |
|------|------|--------|
| 1 | Group 1 — EventBus + GameState | `test_game_state` green |
| 2 | Group 2 + 3 — spell caster, lightning.tres | `test_spell_caster` green |
| 3 | Group 6 + HUD tutorial → human builds HUD | HUD shows health + mana; 1/2 swaps spell + icon |
| 4 | Group 4 + enemy-projectile tutorial → human builds ranged caster | `test_enemy`/`test_enemy_data` green; caster damages player |
| 5 | Group 5 + objective tutorial → human builds switch/door/exit | E flips switch → door opens → exit reachable |
| 6 | Mini-level blockout tutorial → human assembles level | Full traversable level |
| 7 | Group 8 — ADRs + INDEX | — |

---

## Verification

- **Automated (GUT CLI, per ADR-0007):** full suite after each group; `test_health`, `test_projectile`, `test_game_state` must stay green (spell_caster and game_state changes are the regression risk).
- **Manual end-to-end (Week-3 "done when"):** launch `main.tscn` → cast Firebolt/Lightning (1/2, HUD mana drains/regens, icon swaps) → take damage from both enemy types (HUD health drops) → press E on switch → door opens → reach exit → win logged. Exit must be unreachable before the switch.
- Check `boomer-shooter-game/logs/game.log` for `Log.write` breadcrumbs at each step.
