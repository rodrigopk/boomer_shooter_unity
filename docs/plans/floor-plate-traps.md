# Plan: Pressure-Plate Traps — Swinging Blade and Floor Spikes

- **Status:** Implemented
- **Date:** 2026-12-25
- **Deliverable:** a pressure plate, two traps (swinging blade, floor spikes), their
  textures and tests, and a debug scene containing every trap kind.
- **ADR:** [ADR-0035](../adr/0035-pressure-plate-traps-and-trap-data.md)
- **Steps:** [implementation plan](floor-plate-traps-implementation.md)

Items marked *(proposed)* are the agent's calls. Everything else in the behaviour section
is Rodrigo's.

## Intent

Traps punish careless movement and reward knowing the room. They hurt a lot without
killing outright, and a player who knows where the plate is can avoid them. Enemies are
fair game too, so a trap can be turned against an orc.

References: a row of rusted crescent blades on ceiling chains, and a square metal plate
with a 3×3 grid of spikes set into flagstones, with a separate trigger tile.

**Goals:** two traps, one reusable plate, a debug scene with every trap kind, and a third
trap kind being cheap to add later.

**Non-goals:** placing traps in the Undercroft or any other real level; teaching enemies to
avoid or lure; knockback, poison or status effects; disarming traps.

**This has failed if** a trap kills from full health in one hit, hits someone without a
visible cause, or can't be avoided by a player who has spotted the plate.

## Behaviour

```
READY ──plate stepped on──> ACTIVE (~30 s) ──> REARMING (90 s) ──> READY
plate up                    plate sunk         plate still sunk     plate rises, clicks
```

- The plate triggers its traps. They run for about 30 s, stop, and rearm after 1–2 minutes
  (90 s *(proposed)*).
- Both the player and enemies are hurt by traps, and both can trigger plates.
- Active time is rounded up to a whole motion cycle, so a trap always stops in its rest
  pose instead of snapping to it *(proposed)*.
- A sunk plate does nothing when stepped on. It rises when all its traps are ready, so the
  plate itself shows whether the trap is live *(proposed)*.
- Only stepping **onto** a raised plate triggers it. Someone already standing on it when it
  rises is safe until they step off and on again *(proposed)*.
- Trap damage has no attacker (`source = null`), like falls. Enemies don't aggro anyone over
  it, and trap kills give no spell experience.

### Tuning *(all proposed)*

The player has 100 HP. Orcs have 55, casters 40, archers 30.

| | Swinging blade | Floor spikes |
|---|---|---|
| Damage | 45 per hit | 35 per hit |
| Hits to kill the player | 3 | 3 |
| Cycle | 3 s there and back | 2 s: up 0.15, hold 0.6, down 0.35, rest 0.9 |
| Hit limit | once per victim per pass (two passes per cycle); no second hit while the blade turns round against them | once per victim per thrust |
| Active / rearm | 30 s / 90 s | 30 s / 90 s |

### Avoiding them

- **Plate:** 1×1 m, raised 8 cm, in worn metal that stands apart from the flagstones. You can
  step around it or jump it. Its trigger zone is only 15 cm high.
- **Blade:** sweeps across the corridor. It passes the centre every 1.5 s, and walking
  through its path takes about 0.2 s.
- **Spikes:** 2×2 m. Crossing takes about 0.6 s and the spikes rest for 0.9 s per cycle.
  They are 0.6 m tall, so a well-timed jump also clears them.
- Idle traps stay visible and harmless: the blade is held up at one side, and spike tips
  just show in their plate.

## Approaches

1. **Separate plate and traps, linked in the editor — chosen by Rodrigo.** One plate can
   fire several traps from anywhere. It matches levers and gates (ADR-0019). Cost: each
   plate has to be linked when placed.
2. **All-in-one trap with a built-in plate.** Quick to place, but one plate can't fire
   several traps, and moving a plate means overriding each copy.
3. **Event bus with matching IDs.** No direct links, but a mistyped ID fails silently.

## Design

### Scripts

| File | Responsibility |
|---|---|
| `scripts/data/trap_data.gd` | `TrapData` resource: `display_name`, `damage`, `active_duration`, `rearm_duration`, `cycle_duration`. |
| `scenes/traps/trap.gd` | `Trap extends Node3D`: the READY / ACTIVE / REARMING timing, `trigger()`, `is_ready()`, `phase_changed`, and dealing damage. |
| `scenes/traps/swinging_blade.gd` | Blade angle and per-pass hit reset. |
| `scenes/traps/spike_trap.gd` | Spike height, and damage only while extending or up. |
| `scenes/traps/pressure_plate.gd` | `@export var traps: Array[Trap]`; triggers them and mirrors their readiness. |

- `Trap` advances in `_physics_process` through a public `advance(delta)`, so tests can
  step 120 seconds instantly. `trigger()` is ignored unless the trap is ready.
- Subclasses override one method that poses the trap at a time within its cycle, plus one
  that says whether it can hurt right now. The motion maths is pure static functions, as in
  `Torch.flicker_energy()`.
- Damage goes through an `Area3D` that moves with the hazard. While dangerous, it checks
  overlapping bodies every physics tick and calls `Health.of(body).take_damage()` once per
  victim per pass or thrust. Checking continuously matters: someone standing still when the
  spikes rise never "enters" the area.
- Areas sit on no layer and mask `player` + `enemy` (value 6, ADR-0010). Traps don't block
  movement, spells or line of sight.
- The plate reads state from its traps rather than running its own timer, so two plates can
  share a trap and stay in agreement.
- A missing `data` or an empty `traps` list logs a warning through `Log` and does nothing.

Data files: `resources/traps/swinging_blade.tres` and `resources/traps/floor_spikes.tres`.

### Geometry and art

Real 3D shapes, because sprites that turn to face the camera would spoil both motions.

- **Blade:** an extruded crescent (`CSGPolygon3D`, collision off) about 1.8 m wide, hung
  from a ceiling pivot on a chain of two crossed, cut-out textured strips. It swings 45° each
  way. `arm_length` and `swing_angle_deg` are per-instance exports so it can fit other rooms.
  With a 4 m ceiling and a lowest point 0.3 m off the floor, it needs a 6 m wide corridor.
- **Spikes:** a 2×2 m metal plate with nine low-poly cones that rise through the floor.
- **Textures:** rusted metal (64×64), spike base (64×64), pressure plate (32×32) and chain
  (cut-out strip). Drawn in Aseprite at 32 texels/m in DawnBringer 32, with ADR-0028
  import settings. One posed trap is shown in-game before all the art is finished.

### Sound

Existing sounds stand in: chain pull for the plate, swing for the blade, crush for hits.
They play from `AudioStreamPlayer3D` nodes on the trap. `AudioManager` plays at the same
volume everywhere, so a trap set off by an enemy across the level would sound right beside
the player.

### Debug scene

`scenes/levels/debug/debug_traps.tscn`, plus `debug_traps_run.tscn` to launch with F6, laid
out like the other debug scenes. A start area opens onto four 6 m wide lanes:

1. **Spikes**, real timings.
2. **Blade**, real timings.
3. **Gauntlet:** one plate fires three blades and one spike trap, with 10 s active and 5 s
   rearm for quick testing. It uses debug-only data files in `resources/debug/`.
4. **Enemy lane:** an orc at the far end, with a plate and spikes between it and the player.

Health potions sit in the start area. A test checks that every trap in `resources/traps/`
appears in this scene, so a future trap can't be forgotten.

## ADR scope

ADR-0035 records: the plate-to-trap component pattern, the new `TrapData` resource, and
positional sound on props as an exception to ADR-0016's central `AudioManager`.

## Testing

Tests first, in GUT:

- **Trap:** full state sequence and durations, triggers ignored while active or rearming,
  whole-cycle rounding, safe with no data.
- **Damage:** correct amount to player and enemy, once per pass or thrust, again on the next,
  none while idle or rearming, no attacker recorded.
- **Motion:** blade starts and ends each cycle at rest and is lowest at centre; spike height
  at each phase.
- **Plate:** fires every linked trap, ignores presses while sunk, rises only when all traps
  are ready, triggers for enemies, survives an empty list.
- **Debug scene:** every plate is linked and every trap kind is present.

Then: the full suite, a fresh-process check that the saved textures have visible pixels, a
real run of the debug scene with screenshots of both traps idle and active, and the
title → play → win/lose → restart loop.

## Delegation and docs

Approving this plan delegates the trap scenes, the debug scene and the placeholder-quality
Aseprite textures to the agent. On completion, update `README.md`, `docs/GAME_DESIGN.md`,
`docs/ARCHITECTURE.md` and `docs/INDEX.md`.

## Follow-up: hidden blades and bleeding (2026-12-25)

Approved by Rodrigo after the first version. Damage, cooldowns and swing timing are unchanged.

- Idle blades are no longer visible. The blade, chain and hazard retract together above the
  ceiling, behind slits cut in the ceiling and wall. They emerge during the first 0.24 of a
  cycle and retract at the end of the last one. This replaces "the blade is held up at one
  side" above.
- Trap hits bleed for 2 s, visually only: screen-edge droplets for the player, alternating boot
  prints behind moving enemies, and a splash when a trap kills an enemy.
- Art is in `assets/textures/blood/`, with editable `.aseprite` sources.

### Later: screen effects for all player damage

Requested by Rodrigo on 2026-12-25, not started. Add effects like the screen blood to all other
damage the player takes: melee hits, arrows, enemy spells and falls. It needs its own approved
plan. Questions for that plan:

- Does every source show blood, or does each get its own look, such as scorching for fire?
- Should small hits show less than big ones? Trap hits cost 35 to 45 HP, an arrow only 8.
- `Trap.strike()` starts the effect today. Listening to the player's `Health.damaged` signal
  would cover every source in one place, but the signal doesn't say what kind of damage it was.

## Known limits

- Enemies walk over plates freely. A patrol route crossing one will keep setting it off, so
  keep plates off patrol routes when placing traps in real levels.
- The blade needs a tall, wide space. Fitting it into narrower Undercroft corridors means a
  shorter arm or smaller swing, decided when traps are placed there.
