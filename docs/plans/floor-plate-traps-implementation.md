# Pressure-Plate Traps Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a pressure plate, a swinging blade and floor spikes, plus a debug scene containing every trap kind.

**Architecture:** A `Trap` base node owns the ready → active → rearming cycle and dealing damage. `SwingingBlade` and `SpikeTrap` add motion. `PressurePlate` links to traps through an exported array and mirrors their state.

**Tech Stack:** Godot 4.6, typed GDScript, GUT, Aseprite CLI/Lua.

**Spec:** [floor-plate-traps.md](floor-plate-traps.md) and [ADR-0035](../adr/0035-pressure-plate-traps-and-trap-data.md)

- **Status:** Implemented

## Global Constraints

- Work on branch `feature/floor-plate-traps`. **Never commit until Rodrigo asks** (`CLAUDE.md`), so tasks end with a green test run, not a commit.
- Paths below are relative to `boomer-shooter-game/`. Run commands from there.
- Static typing everywhere. Diagnostics through `Log`, never `print()`.
- Trap areas: `collision_layer = 0`, `collision_mask = 6` (player + enemy).
- Trap damage always passes `source = null`, through `Health.of(body)`.
- Blade: damage 45, cycle 3.0 s. Spikes: damage 35, cycle 2.0 s. Both: active 30 s, rearm 90 s.
- Art: DawnBringer 32, 32 texels/m, lossless, mipmaps on, `detect_3d/compress_to=0`, material `texture_filter = 2`.
- Real levels are not changed.
- One test file: `godot --headless -s addons/gut/gut_cmdln.gd -gselect=<file>.gd -gexit`
- Full suite: `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit`
- After adding a `class_name`, run `godot --headless --import` so Godot registers it.

## Review Focus

1. A long frame that crosses a state change: the trap lands in the right state, with leftover time carried over. (Task 1)
2. A victim dying or being freed during a strike: no error, and other victims are still hit. (Task 1)
3. Someone standing still where spikes rise: they are hit, although they never entered the area. (Task 3)
4. Two plates sharing one trap: both sink and rise together. (Task 4)
5. Someone standing on a plate as it rises: it doesn't fire until they step off and on again. (Task 4)

---

### Task 1: Trap data and shared trap behaviour

**Files:** create `scripts/data/trap_data.gd`, `scenes/traps/trap.gd`; test `test/test_trap.gd`

**Interfaces — produces:**

```gdscript
class_name TrapData extends Resource
@export var display_name: String = ""
@export var damage: int = 0
@export var active_duration: float = 30.0
@export var rearm_duration: float = 90.0
@export var cycle_duration: float = 2.0

class_name Trap extends Node3D
enum Phase { READY, ACTIVE, REARMING }
signal phase_changed(phase: Phase)
@export var data: TrapData
@export var hazard: Area3D
@export var motion_sound: AudioStreamPlayer3D   # played at the start of each strike
@export var hit_sound: AudioStreamPlayer3D
func trigger() -> bool          # false unless READY with data
func is_ready() -> bool
func get_phase() -> Phase
func advance(delta: float) -> void              # called by _physics_process
func strike(body: Node3D) -> void               # one hit per victim per strike
static func active_time(trap_data: TrapData) -> float
# Overridden by trap kinds; time is within the cycle, in seconds:
func _pose(_time: float) -> void
func _is_dangerous(_time: float) -> bool        # base: true
func _strikes_per_cycle() -> int                # base: 1
```

- [x] **Step 1: Write failing tests** using data of damage 10, active 5, rearm 7, cycle 2:
  - `test_active_time_rounds_up_to_whole_cycles`: `active_time` is `6.0`; with active 6 it stays `6.0`.
  - `test_runs_through_every_state`: `trigger()` is true and state is ACTIVE; after `advance(5.9)` ACTIVE; after `advance(0.2)` REARMING; after `advance(7.0)` READY. `phase_changed` is emitted 3 times.
  - `test_trigger_is_ignored_while_busy`: `trigger()` is false in ACTIVE and in REARMING, and doesn't extend either.
  - `test_long_frame_carries_time_over`: trigger, `advance(8.0)` gives REARMING; a further `advance(5.0)` gives READY.
  - `test_strike_hits_once_until_next_strike`: two `strike(body)` calls take 10 HP; after `advance(2.0)` another takes 10 more.
  - `test_strike_is_harmless_when_not_active`: no HP lost in READY or REARMING.
  - `test_damage_has_no_source`: `Health.damaged` is emitted with `[10, null]`.
  - `test_freed_or_dead_victim_is_safe`: kill and free one body mid-strike; a second body is still hit.
  - `test_body_without_health_is_ignored` and `test_missing_data_never_triggers`: no error; `trigger()` is false.
- [x] **Step 2:** Run `test_trap.gd`. Expected: fails, `Trap` not found.
- [x] **Step 3: Implement both scripts.** `advance` loops, spending `delta` up to each state boundary. Record victims by instance ID and clear them when the strike index (`floor(elapsed / (cycle / _strikes_per_cycle()))`) changes. While dangerous, `_physics_process` passes `hazard.get_overlapping_bodies()` to `strike`. On leaving ACTIVE, call `_pose(0.0)`. Exports are null-safe. Treat `cycle_duration <= 0` like missing data and log a warning.
- [x] **Step 4:** Import, then run `test_trap.gd`. Expected: all pass.

### Task 2: Swinging blade motion

**Files:** create `scenes/traps/swinging_blade.gd`, `resources/traps/swinging_blade.tres`; test `test/test_swinging_blade.gd`

**Interfaces — consumes:** `Trap`, `TrapData`. **Produces:**

```gdscript
class_name SwingingBlade extends Trap
@export var pivot: Node3D                  # rotates about local Z; the blade hangs along -Y
@export var arm: Node3D                    # chain, scaled to arm_length
@export var blade: Node3D                  # placed at -arm_length
@export var arm_length: float = 3.7        # pivot to lowest point
@export var swing_angle_deg: float = 45.0  # negative rests on the other side
static func swing_angle(time: float, cycle: float, max_angle: float) -> float
```

- [x] **Step 1: Write failing tests:**
  - `test_swing_starts_and_ends_at_rest`: `swing_angle` for cycle 3, max 1 is `1.0` at t = 0 and 3, `0.0` at 0.75 and 2.25, `-1.0` at 1.5.
  - `test_hits_twice_per_cycle`: a body struck at 0.75 s and again at 2.25 s takes 90 damage.
  - `test_ready_pose_is_at_rest`: after `_ready`, `pivot.rotation.z` equals `deg_to_rad(45)`.
  - `test_data_values`: the `.tres` has damage 45, cycle 3, active 30, rearm 90.
- [x] **Step 2:** Run it. Expected: fails, `SwingingBlade` not found.
- [x] **Step 3: Implement** with `max_angle * cos(TAU * time / cycle)` and two strikes per cycle.
- [x] **Step 4:** Import and run. Expected: all pass.

### Task 3: Floor spike motion

**Files:** create `scenes/traps/spike_trap.gd`, `resources/traps/floor_spikes.tres`; test `test/test_spike_trap.gd`

**Interfaces — consumes:** `Trap`, `TrapData`. **Produces:**

```gdscript
class_name SpikeTrap extends Trap
const RISE := 0.15
const HOLD := 0.6
const FALL := 0.35
@export var spikes: Node3D
@export var spike_height: float = 0.6
@export var tip_height: float = 0.05      # visible when idle
static func extension(time: float) -> float   # 0 retracted, 1 fully up
```

- [x] **Step 1: Write failing tests:**
  - `test_extension_over_a_cycle`: `0` at 0, `1` at 0.15 and 0.75, `0.5` at 0.925, `0` at 1.1 and 1.9.
  - `test_only_dangerous_while_rising_or_up`: a strike takes 35 HP at 0.1 s and 0.5 s, and nothing at 0.9 s or 1.5 s.
  - `test_standing_still_is_hit`: a real `CharacterBody3D` (layer 2, with `Health`) sits in the hazard area before `trigger()`; after 0.4 s of physics frames it has lost exactly 35 HP.
  - `test_data_values`: the `.tres` has damage 35, cycle 2, active 30, rearm 90.
- [x] **Step 2:** Run it. Expected: fails, `SpikeTrap` not found.
- [x] **Step 3: Implement.** Move `spikes.position.y` between `tip_height - spike_height` and `0`. The hazard box is fixed at 0.6 m high, so a jump can clear it.
- [x] **Step 4:** Import and run. Expected: all pass.

### Task 4: Pressure plate

**Files:** create `scenes/traps/pressure_plate.gd`; test `test/test_pressure_plate.gd`

**Interfaces — consumes:** `Trap.trigger()`, `is_ready()`, `phase_changed`. **Produces:**

```gdscript
class_name PressurePlate extends Node3D
@export var traps: Array[Trap] = []
@export var trigger_area: Area3D
@export var plate_mesh: Node3D
@export var click_sound: AudioStreamPlayer3D
@export var sink_depth: float = 0.07
func press(body: Node3D) -> void    # connected to trigger_area.body_entered
func is_sunk() -> bool              # true while any linked trap is not ready
```

- [x] **Step 1: Write failing tests:**
  - `test_press_fires_every_linked_trap`: two traps become ACTIVE, `is_sunk()` is true, and the mesh is 0.07 m lower.
  - `test_press_while_sunk_does_nothing`: state and remaining time are unchanged.
  - `test_rises_only_when_all_traps_are_ready`: with rearm times 1 and 5, it stays sunk until the slower trap is ready.
  - `test_enemy_and_player_trigger_it`, and `test_body_without_health_does_not`.
  - `test_plates_sharing_a_trap_agree`: pressing A makes B sunk; both rise together.
  - `test_standing_on_rising_plate_does_not_refire`: a real body stays in the area through a full cycle of short durations; the trap stays READY. Moving it out and back fires the trap.
  - `test_empty_or_null_links_are_safe`: no error, and the plate never sinks.
- [x] **Step 2:** Run it. Expected: fails, `PressurePlate` not found.
- [x] **Step 3: Implement.** Set the height directly from `is_sunk()` on each `phase_changed`. Click on both sinking and rising. Log a warning in `_ready` when there are no usable links.
- [x] **Step 4:** Import and run. Expected: all pass.

### Task 5: Textures and trap scenes

**Files:** create `assets/textures/traps/{rusted_metal,spike_base,pressure_plate,chain}.aseprite` with matching `.png` and `.png.import`; `scenes/traps/{swinging_blade,spike_trap,pressure_plate}.tscn`; test `test/test_trap_scenes.gd`

**Interfaces — produces:** three scenes with every export above assigned. Origins: blade at the ceiling pivot, spikes and plate at floor level.

- [x] **Step 1: Write failing tests:** each scene instantiates with all node exports assigned; each trap has its `data`; every `Area3D` has layer 0 and mask 6; no `CSGShape3D` has `use_collision`; each texture loads with at least one opaque pixel, and every opaque pixel is in `dawnbringer_32.gpl`.
- [x] **Step 2:** Run it. Expected: fails, scenes missing.
- [x] **Step 3: Draw the textures** with Aseprite's Lua API: rusted metal 64×64, spike base 64×64, pressure plate 32×32, chain 8×32 with transparency. Copy import settings from `assets/textures/props/door.png.import`.
- [x] **Step 4: Build the scenes.** Blade: crescent `CSGPolygon3D`, 1.8 m wide and 0.1 m thick, with two crossed alpha-scissor chain strips. Spikes: 2×2 m base and nine 6-sided cones in a 3×3 grid. Plate: 1×1 m, raised 0.08 m, with a trigger box 0.15 m high. Sounds: `pull_chain.mp3`, `swing.mp3`, `crush.mp3`.
- [x] **Step 5:** Import and run. Expected: all pass.
- [x] **Step 6: Check the look with Rodrigo.** Capture the posed blade and raised spikes at 640×360 beside the player's eye height, and share the images. Wait for his OK before polishing the art.

### Task 6: Debug scene

**Files:** create `scenes/levels/debug/debug_traps.tscn`, `scenes/levels/debug/debug_traps_run.tscn`, `resources/debug/{trap_blade_fast,trap_spikes_fast}.tres`; test `test/test_debug_traps.gd`

**Interfaces — consumes:** the three scenes from Task 5.

- [x] **Step 1: Write failing tests:** every plate has at least one link and no null links; every `.tres` in `resources/traps/` is the `data` of some trap in the scene; one plate links three blades and one spike trap; the scene has an enemy and a potion; the run scene has a player, HUD and game-over overlay.
- [x] **Step 2:** Run it. Expected: fails, scene missing.
- [x] **Step 3: Build the four lanes from the spec.** Each is 6 m wide with a 4 m ceiling, stone walls and floor, and torches. Copy the run scene from `debug_platforming_run.tscn`. Fast data: active 10, rearm 5, normal damage and cycles. Whole-cycle rounding makes the fast blades run 12 s. Give alternate gauntlet blades a negative swing angle.
- [x] **Step 4:** Import and run. Expected: all pass.

### Task 7: Playtest and docs

**Files:** modify `../README.md`, `../docs/GAME_DESIGN.md`, `../docs/ARCHITECTURE.md`, `../docs/INDEX.md`

- [x] **Step 1:** Run the debug scene for real. Confirm: each plate fires its traps; hits cost 45 and 35 HP; a player standing on spikes dies on the third thrust; the orc crossing a plate triggers it and is hurt; walking around and jumping over a plate both avoid it; idle traps are harmless.
- [x] **Step 2:** Capture both traps idle and active, and inspect placement and readability. Check `logs/game.log` for warnings and errors.
- [x] **Step 3:** Run the full suite. Expected: 0 failures.
- [x] **Step 4:** Play title → play → win/lose → restart.
- [x] **Step 5:** Document the traps and debug scene. Set both plans to Implemented. Report what was and wasn't verified, then ask whether to commit.
