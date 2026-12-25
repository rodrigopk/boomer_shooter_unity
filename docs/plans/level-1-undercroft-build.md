# Level 1 — The Undercroft: Build Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

- **Status:** Implemented 2026-12-25
- **Date:** 2026-12-25

**Goal:** Build the approved Undercroft map as a playable Godot level and make it the level
the title screen starts.

**Architecture:** A committed builder scene (`res://tools/levels/build_undercroft.tscn`)
creates the level from layout data and saves `res://scenes/levels/undercroft.tscn` plus its
bot route.
- Room geometry is `CSGBox3D` walls, floors and ceilings, built the same way as Torch Keep.
- Both spiral stairs are copies of Torch Keep's proven `ExitVault/SpiralStair` subtree.
- Gameplay uses the existing components: `Door`, `GateLever`, `ObjectiveSwitch`,
  `LevelExit`, `Enemy` and torches.
- One small piece is new: a `LockedDoor` prompt area.
- No wand or magic changes. The magic system is being refactored soon, so the Drowned
  Shrine stays an empty optional room for now.

**Tech Stack:** Godot 4.6 (GL Compatibility), statically typed GDScript, GUT 9.

**Spec:** [`docs/plans/level-1-dungeon-entrance-map.md`](level-1-dungeon-entrance-map.md)
(approved 2026-12-25), and its rendered map artifact.

## Global Constraints

- **Coordinates:** 1 map square = 1 m. World `x` = map `x`, world `z` = map `y` (north
  = −z). Floor height 0 = the Tower Foot floor. Topology and route must match the map.
  Positions may shift by up to 2 m to fit the copied stairs.
- **Walls and floors:** walls are 0.45 m thick and 4 m tall (rooms ≥ 18 m across get 6 m),
  matching Torch Keep. Floors are 0.5 m slabs whose top is the floor height. Textures
  reuse `wall_stone.png`, `floor_stone.png` and `door.png`, with `texture_filter = 2`.
  `uv1_scale` gives 2 m per tile horizontally and 1.6 m vertically on walls, and 2 m × 2 m
  on floors and ceilings.
- **Drops:** no walk-off drop on the critical path may be more than 1.5 m. Fall damage
  starts at about 1.8 m (`FallDamage.BASE_SAFE_SPEED` = 6 m/s). So the cistern water sits
  at **−1.5 m** (the map said −2), and the balcony edge is 1.5 m above the Library floor.
- **Stairs:** reuse Torch Keep's spiral (radius 3.8 m, 9.6 m tall, 9×9 m bottom chamber).
  The Tower stair climbs **0 → +9.6** and the Descent stair goes **0 → −9.6** (the map
  said +6 and −8).
- **Locked door prompt:** the copy is exactly `The door is closed.`
- **Gates:**
  - L1 = `GateLever` → G1 (Cistern Gate, `follows_level_objective = false`).
  - L2 = `ObjectiveSwitch` → S (Seal Gate) and SC (Crypt shortcut), both
    `follows_level_objective = true`, and it arms the `LevelExit`.
- **Enemies:** 13 Melee Chasers (`res://resources/enemies/melee_chaser.tres`) and 8 Ranged
  Casters (`ranged_caster.tres`), at the map's positions, spawned 1 m above their floor.
- **Text-first workflow:** the builder is the source of truth until the human starts hand
  editing `undercroft.tscn` in the editor. After that, don't re-run it without the
  human's OK, because it overwrites the scene.
- **Logging and tests:** use `Log` for diagnostics, no `print()`. Every task leaves the GUT
  suite green.

## Review Focus

1. **Barred window:** casters in the Warden's Court must not see, shoot or aggro the
   player through the Hall's window. The window gets an invisible world-layer blocker, so
   movement, projectiles and the enemies' line-of-sight ray all stop there. Covered by a
   ray test in Task 3.
2. **Tower stair round trip:** the player can climb from the Tower Foot to the locked door
   and walk back down without falling through the landing's stair hole or getting stuck at
   its edge. Covered by the bot route in Task 5, which starts with that round trip.
3. **No early exit:** with L2 off, there must be no route into the Warden's Court or the
   Descent Stair. S and SC are the only ways in. Covered in Task 3 (closed-gate ray checks)
   and Task 4 (the exit is disarmed until L2).
4. **Locked door prompt:** entering the area shows the prompt, leaving clears it, and
   unloading the level mid-prompt (death → restart) also clears it, so the crosshair text
   never sticks. Covered in Task 1.
5. **Out of the water:** a player who drops into the cistern pool can climb out by the
   corner ramps without taking damage. Covered by the bot route and a probe in Task 5.

---

### Task 0: ADR check (only with the human's OK)

Committing a builder script that generates a level scene is a new way of authoring levels,
and a future contributor would ask why the level is generated. Ask the human whether to
record it as **ADR-0033 "Levels blocked out by committed builder scripts"**. If yes, copy
`docs/adr/template.md`, draft it as `Proposed`, add it to the ADR table in `docs/INDEX.md`,
and present it as an artifact. If no, skip this task. Either way, keep going.

### Task 1: `LockedDoor` prompt area

**Files:**
- Create: `boomer-shooter-game/scripts/locked_door.gd`
- Test: `boomer-shooter-game/test/test_locked_door.gd`

**Interfaces:**
- Produces: `class_name LockedDoor extends Area3D`, with `@export var prompt: String = "The door is closed."`.
  It emits `EventBus.interaction_prompt_changed(self, prompt)` when a body in group
  `player` enters, and `(self, "")` when it exits or on `_exit_tree` while the player is
  in range. Interact presses do nothing. It follows `objective_switch.gd`'s in-range
  pattern.

- [ ] **Step 1: Write the failing tests** with `watch_signals(EventBus)` and a
  `CharacterBody3D` in group `player`, calling `_on_body_entered` / `_on_body_exited`
  directly:
  - `test_player_entering_shows_closed_prompt`:
    `assert_signal_emitted_with_parameters(EventBus, "interaction_prompt_changed", [door, "The door is closed."])`
  - `test_player_leaving_clears_prompt`: last emit is `[door, ""]`.
  - `test_non_player_body_shows_nothing`: emit count 0.
  - `test_freeing_while_in_range_clears_prompt`: enter, then `door.free()`; the last
    emit is `[door, ""]`.
- [ ] **Step 2:** Run
  `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gselect=test_locked_door -gexit`.
  It should FAIL because the script is missing.
- [ ] **Step 3:** Implement `locked_door.gd` as described in Interfaces.
- [ ] **Step 4:** Run the same command. It should PASS. Then run the full suite: green.

### Task 2: Geometry helpers for the builder

**Files:**
- Create: `boomer-shooter-game/tools/levels/level_geometry.gd`
  (`class_name LevelGeometry extends RefCounted`, static functions only)
- Test: `boomer-shooter-game/test/test_level_geometry.gd`
- Modify: `boomer-shooter-game/export_presets.cfg`. Set `exclude_filter="tools/*"` in both
  presets so builder code never ships.

**Interfaces:**
- Produces:
  - `static func wall_segments(length: float, height: float, openings: Array[Vector3]) -> Array[Rect2]`
    - Each opening is `Vector3(from, to, top)`: metres along the wall from its start, and
      the opening's top height above the floor.
    - Returns the solid rectangles in wall space: `position.x` along the wall,
      `position.y` up, and `size`. That's the full-height pieces between openings, plus a
      lintel above each opening from `top` to `height`.
  - `static func ramp_box(from: Vector3, to: Vector3, width: float, thickness: float) -> Transform3D`
    returns a transform whose basis is scaled so that a 1×1×1 box becomes a ramp slab.
    The slab's top surface runs from `from` to `to`.
  - `static func uv_scale(face_size: Vector2, tile: Vector2) -> Vector3` returns
    `Vector3(face_size.x / tile.x, face_size.y / tile.y, 1)`.

- [ ] **Step 1: Write the failing tests:**
  - `test_wall_without_openings_is_one_segment`:
    `wall_segments(10, 4, [])` → `[Rect2(0, 0, 10, 4)]`.
  - `test_centered_door_gives_two_sides_and_lintel`:
    `wall_segments(10, 4, [Vector3(4, 6, 3)])` contains `Rect2(0,0,4,4)`,
    `Rect2(6,0,4,4)` and `Rect2(4,3,2,1)`.
  - `test_opening_at_wall_end_has_no_zero_width_piece`: `Vector3(8, 10, 3)` gives no
    segment with `size.x <= 0`.
  - `test_full_height_opening_has_no_lintel`: `Vector3(4, 6, 4)` gives 2 segments.
  - `test_ramp_box_top_surface_meets_endpoints`: `ramp_box(Vector3(0,0,0), Vector3(0,1.5,-4), 2, 0.3)`.
    The transformed top-face points at local `(0, 0.5, 0.5)` and `(0, 0.5, -0.5)`
    land on `from` and `to` respectively, within 0.01.
  - `test_uv_scale_divides_by_tile`:
    `uv_scale(Vector2(12, 4), Vector2(2, 1.6))` → `Vector3(6, 2.5, 1)`.
- [ ] **Step 2:** Run with `-gselect=test_level_geometry`: FAIL (class missing).
- [ ] **Step 3:** Implement the three functions.
- [ ] **Step 4:** Run it again: PASS. Full suite: green.

### Task 3: Builder scene for the blockout (geometry, stairs, player)

**Files:**
- Create: `boomer-shooter-game/tools/levels/build_undercroft.gd` and
  `build_undercroft.tscn` (a root `Node` with that script)
- Create (generated): `boomer-shooter-game/scenes/levels/undercroft.tscn`
- Test: `boomer-shooter-game/test/test_undercroft_level.gd` (structure checks only, not
  layout pixel values)

**Interfaces:**
- Consumes: `LevelGeometry.*` (Task 2).
- Produces: the scene `undercroft.tscn`. Its root is `Node3D` named `Undercroft`, with
  these direct children:
  - kept from Torch Keep with their names and wiring intact: `Player`, `Hud`,
    `GameOverOverlay`, `WorldEnvironment`, `FillLight`;
  - one `Node3D` per area, named `TowerFoot`, `TowerLanding`, `Gatehouse`, `LongGallery`,
    `GreatHall`, `Library`, `FloodedCistern`, `DrownedShrine`, `OssuaryCrypt`,
    `BoneChapel`, `WardensCourt`, `DescentLanding`, `DescentStair`;
  - empty containers `Gates`, `Levers` and `Enemies`, filled in Task 4.

How it works: run
`godot --headless --path boomer-shooter-game res://tools/levels/build_undercroft.tscn`.
It instantiates `res://scenes/levels/torch_keep.tscn`, keeps the five nodes above, frees
the rest, adds the new areas, sets `owner` on every new node, packs the scene, saves it,
and quits. Nodes are built outside the tree, so no gameplay `_ready` runs at build time.

- [ ] **Step 1: Write the failing structure tests** (load the saved scene; don't add it to
  the tree):
  - `test_undercroft_has_every_area`: all 13 area nodes exist.
  - `test_undercroft_keeps_player_and_hud`: `Player` and `Hud` exist.
  - `test_player_starts_in_tower_foot`: `Player.position` is within the TowerFoot chamber,
    which is 9×9 m centred on map `(12, 22)`, with y between 0 and 1.
- [ ] **Step 2:** Run with `-gselect=test_undercroft_level`: FAIL (scene missing).
- [ ] **Step 3: Areas.** Encode the map's rooms, passages, alcoves, pillars, crypt walls
  and heights as one layout array of dictionaries at the top of `build_undercroft.gd`.
  For each room, build the floor, the ceiling, and the walls with
  `LevelGeometry.wall_segments` for its openings (2 m-wide passages, 3 m for the Seal
  Gate). Set `use_collision = true` on every solid box.
  - **Height changes:** `ramp_box` for the steps up to the Library (0 → +1.5), the two
    balcony ramps (+1.5 → +3), the four ramps out of the pool (−1.5 → 0), the crypt ramp
    (0 → −1), the shortcut ramp (−1 → 0), and the dais (+1).
  - **Pool floor:** at −1.5, with a separate darker floor material (albedo
    `Color(0.35, 0.45, 0.55)` × `floor_stone.png`) so it reads as water.
- [ ] **Step 4: Stairs.** Copy Torch Keep's `ExitVault/SpiralStair` subtree twice with
  `duplicate()`.
  - **Descent Stair:** place it with its top at y 0, centred on map `(86, 30)`. Shift the
    Descent Stair east from the map's `(84, 30)` so its 12×10 landing fits east of the
    court.
  - **Tower Foot:** place it at y +9.6, so its 9×9 chamber floor is at 0, centred on map
    `(12, 22)`. Replace the chamber wall that faces the Gatehouse with `wall_segments`
    pieces that leave a 2 m doorway.
  - **Landings:** build a 12×10 landing room above each stair. Copy Torch Keep's
    `ExitVault/Floor` slab with its `StairOpening` cylinder for the hole. The
    `TowerLanding` (at +9.6) has a ceiling and no open exits. The `DescentLanding` (at 0)
    opens west onto the court passage.
  - **Orientation:** rotate each copy about Y so the stair's top step is reachable from
    the landing's door side and its foot is reachable from the chamber doorway.
- [ ] **Step 5: Barred window.**
  - Visible bars: `CSGCylinder3D`s 0.06 m in radius, 0.3 m apart, with no collision.
  - Blocker: one invisible `StaticBody3D` with a `BoxShape3D` filling the opening, on
    collision layer 1.
- [ ] **Step 6:** Run the builder, then the structure tests: PASS. Full suite: green.
- [ ] **Step 7: Headless probe** (a scratch script, not committed). Load the level and
  check two things:
  - **Floors:** a downward world-mask ray hits a floor under every point of the map route.
  - **Barred window:** a ray from the Court through the window to the Hall is blocked.
    Rays through G1, S and SC are blocked while those gates are closed. Gates go in
    during Task 4, so re-run this probe there.
- [ ] **Step 8: Visual check.** Capture in-game screenshots from the player's eye
  height: Tower Foot, Tower Landing, Great Hall (looking at the window), Cistern,
  Crypt, Court and Descent. Inspect them for gaps, z-fighting, stretched textures and
  unlit areas. Fix and rebuild.

### Task 4: Gameplay wiring (gates, levers, locked door, exit, enemies, torches)

**Files:**
- Modify: `boomer-shooter-game/tools/levels/build_undercroft.gd`
- Regenerate: `boomer-shooter-game/scenes/levels/undercroft.tscn`
- Test: `boomer-shooter-game/test/test_undercroft_level.gd`

**Interfaces:**
- Consumes:
  - `LockedDoor` (Task 1);
  - `Door` (`door_mesh`, `follows_level_objective`, `hinge_side`, `swing_inward`), and
    `GateLever.gate` / `chain_sprite`;
  - `ObjectiveSwitch.chain_sprite`, and `LevelExit`.
- Produces these node names under the containers:
  - `Gates/CisternGate`, `Gates/SealGate`, `Gates/CryptShortcut`;
  - `Levers/LibraryLever` (GateLever), `Levers/ChapelLever` (ObjectiveSwitch);
  - `TowerLanding/LockedDoor`, `DescentStair/LevelExit`;
  - 21 enemies under `Enemies`.

- [ ] **Step 1: Write the failing structure tests:**
  - `test_library_lever_opens_cistern_gate_only`: `LibraryLever.gate == CisternGate`,
    and `CisternGate.follows_level_objective == false`.
  - `test_chapel_lever_is_the_objective`: `ChapelLever` is an `ObjectiveSwitch` and not a
    `GateLever`. `SealGate` and `CryptShortcut` both have
    `follows_level_objective == true`.
  - `test_locked_door_prompt_copy`: `LockedDoor.prompt == "The door is closed."`.
  - `test_enemy_mix`: `Enemies` has 21 children, 13 with
    `data.resource_path.ends_with("melee_chaser.tres")` and 8 with
    `ranged_caster.tres`.
  - `test_level_exit_sits_in_descent_chamber`: `LevelExit` is less than 1.5 m above the
    chamber floor at −9.6.
- [ ] **Step 2:** Run with `-gselect=test_undercroft_level`: the new tests FAIL.
- [ ] **Step 3: Gates.** Each gate is a `Door` with a `CSGBox3D` `DoorMesh`, whose width
  matches its passage (G1 2 m, S 3 m, SC 2 m), 3 m tall and 0.3 m thick, at y 1.5, using
  the door material. Rotate each `Door` about Y so its local +Z faces its approach side:
  - G1 faces north, toward the Hall: 180°.
  - S faces west, toward the Hall: −90°.
  - SC faces south, toward the Crypt: 0°.
  Keep the default `hinge_side` and `swing_inward`. Wire `door_mesh` with a NodePath,
  following ADR-0019.
- [ ] **Step 4: Levers.** Build each lever the way Torch Keep's `InnerLever` is built: an
  `Area3D` on layer 0 with mask 2, a `Gargoyle` `AnimatedSprite3D` (`pixel_size` 0.0125,
  `double_sided` false, `texture_filter` 0, `gargoyle_chain.res`, animation `pull_down`)
  at local z −0.53, and a 0.8 m `BoxShape3D` collision shape.
  - **L1:** on the balcony's north wall at map `(40.6, 7.1)`, y = 3 + 1.35, rotation 0.
  - **L2:** on the Bone Chapel's east wall at map `(79.4, 64.4)`, y = −1 + 1.35, rotation
    −90°.
  Wire `chain_sprite`, and L1's `gate`.
- [ ] **Step 5: The rest.**
  - **LockedDoor:** an `Area3D` with a 3 × 2.5 × 2 m box, layer 0, mask 2, in front of a
    solid door slab (the door texture on a `CSGBox3D`, 2 × 3 × 0.3 m, with collision) on
    the Tower Landing's far wall.
  - **LevelExit:** copy Torch Keep's `LevelExit` (area and mesh) into the Descent
    chamber.
  - **Enemies:** instantiate `res://scenes/enemies/enemy.tscn` with `data` set, at the map
    positions.
  - **Torches:** instantiate `res://scenes/props/torch.tscn` 0.35 m off a wall at floor
    + 2.1 m, about every 8 m along the route's walls. Put only 2 in the whole Crypt so it
    reads as dark; that's the contrast the map calls for. Keep the existing landing and
    chamber torches from the copied stairs.
- [ ] **Step 6:** Run the builder, then the tests: PASS. Full suite: green.
- [ ] **Step 7: Headless checks.**
  - Re-run Task 3's gate rays: closed gates block.
  - Call `LibraryLever.activate()`: after 2.5 s, the G1 ray is clear and S/SC are still
    blocked.
  - Call `ChapelLever.activate()`: S and SC are clear, and `LevelExit.is_armed()` is true.
- [ ] **Step 8: Wall-mounted props** (following CLAUDE.md's delegated-prop checklist).
  Capture each lever and the locked door from straight on and from a 45° approach.
  Check that the sprite sits flush on its wall and the prompt area is reachable from the
  playable side. Report what passed.

### Task 5: Bot route and playtests

**Files:**
- Modify: `boomer-shooter-game/tools/levels/build_undercroft.gd` (also writes the route)
- Create (generated): `boomer-shooter-game/scenes/levels/undercroft_bot_route.tres`
- Modify: `tools/run_bot_matches.sh` (add an `undercroft` level case)

**Interfaces:**
- Consumes: `BotRoute` (`points`, `interact_at`).
- Produces the route:
  - It starts with a round trip from the Tower Foot up the tower helix to the
    `LockedDoor` area and back down: Torch Keep's helix points, transformed like the
    Tower copy, then the same points reversed.
  - `points`: the map route, with each point's floor height as y.
  - The Descent helix: Torch Keep's route points from `(2.65, 0, -23.5)` to the foot of
    the stair, moved and rotated by the same transform as the Descent copy.
  - `interact_at`: the indices of the L1 and L2 points.

- [ ] **Step 1:** Generate the route and run one match:
  `godot --headless --fixed-fps 60 res://scenes/debug/bot_match.tscn -- --bot --scene=res://scenes/levels/undercroft.tscn --route=res://scenes/levels/undercroft_bot_route.tres --profile=skilled --seed=1`.
  Expected: telemetry `{"ev":"end","outcome":"won"}`, with `[Door] Opened` for G1, then S
  and SC, in `logs/game.log`.
- [ ] **Step 2:** Run `tools/run_bot_matches.sh undercroft-1 5 "novice average skilled" undercroft`
  and report the win rate and median run time per profile.
  - If the skilled profile wins less than 80% of runs, cut the enemies in the room where
    most deaths happen by one at a time, rebuild, and re-run. That's value tuning, so it
    needs no plan change.
  - Record the final counts in the map plan's area table.
- [ ] **Step 3: Pool exit probe.** Teleport the player into each pool quadrant. Walk to
  the nearest corner ramp. Check that the player ends on a walkway at y ≈ 0 with no HP
  lost.

### Task 6: Make it the title-screen level

**Files:**
- Modify: `boomer-shooter-game/scenes/ui/title_screen.gd`
  (`GAME_SCENE := "res://scenes/levels/undercroft.tscn"`)
- Move (`git mv`): `scenes/levels/torch_keep.tscn` and `torch_keep_bot_route.tres` →
  `scenes/levels/debug/`
- Update the Torch Keep path in:
  - `tools/levels/build_undercroft.gd`, `tools/run_bot_matches.sh`,
    `scripts/debug/bot_match.gd` (any default path);
  - `docs/DEV_SETUP.md`;
  - the `README.md` intro, core loop, level list and Tests row;
  - the `GAME_DESIGN.md` level objective section.
- Update `docs/INDEX.md`: this plan → Implemented, map plan → Implemented.

- [ ] **Step 1:** Make the moves and edits. Run
  `godot --headless --path boomer-shooter-game --import`. Then
  `grep -rn "levels/torch_keep" --include="*.gd" --include="*.tscn" --include="*.tres" --include="*.sh" --include="*.md" .`
  should only show `levels/debug/` paths.
- [ ] **Step 2:** Run the full GUT suite: green, with the count updated in the README.
- [ ] **Step 3:** Check the loop from title → play → win/lose → restart. Run one bot match
  that wins (Task 5, Step 1), and one launch from the title scene where the player is
  killed and restarted, by reading `logs/game.log`.
- [ ] **Step 4:** Commit only when the human asks, following the merge-to-main habit.
