# ADR-0035: Pressure-plate traps — linked components, `TrapData`, and positional sound

- **Status:** Accepted
- **Date:** 2026-12-25

## Context

The game is getting its first environmental hazards: a swinging blade and floor spikes, both
set off by floor pressure plates ([plan](../plans/floor-plate-traps.md)). More trap kinds are
likely, and whatever pattern these two use will be copied.

- One plate should be able to fire several traps, such as a row of blades, from anywhere in
  a room.
- Traps share a life cycle (ready, active, rearming) but move differently.
- Traps hurt both the player and enemies, and nobody should be blamed for the damage.
- Enemies can set traps off anywhere in a level. `AudioManager` (ADR-0016) plays every sound
  at the same volume regardless of distance, so a far-off trap would sound close by.

## Decision

**1. Plates and traps are separate components, linked in the editor.** `PressurePlate`
exports an `Array[Trap]`, following ADR-0019. It calls `trigger()` on each trap and follows
their `phase_changed` signals to show whether it is live. The trap owns its state and timing.
The plate has no timer of its own, so plates that share a trap always agree.

**2. A `Trap` base script owns what traps share:** the ready → active → rearming cycle,
finding victims through an `Area3D` on no layer that masks `player` and `enemy` (ADR-0010),
and damage through `Health.of()` (ADR-0018) with `source = null`, limited to one hit per
victim per strike. Each trap kind extends it with only its motion and its dangerous moments.

**3. Tunable values live in a `TrapData` resource** (ADR-0004): name, damage, and active,
rearm and cycle durations. Values that depend on the room, such as a blade's arm length, are
exports on the placed trap.

**4. Trap and plate sounds are positional.** They play from `AudioStreamPlayer3D` nodes in
the prop's own scene. This is a narrow exception to ADR-0016, which rejected positional audio
for the MVP and left it open to revisit. Global feedback, including the player's hurt sound,
stays in `AudioManager`.

## Alternatives considered

- **All-in-one trap scenes with a built-in plate** — quickest to place, but one plate can't
  fire several traps, and moving a plate means overriding each copy.
- **Event bus with matching IDs** — needs no direct links, but a mistyped ID fails silently.
  The link is local to one room, so it doesn't need a global signal.
- **Timer in the plate** — plates sharing a trap could disagree about whether it is ready.
- **Exported values with no data resource** — fewer files, but retuning a trap kind would
  mean editing every placed copy.
- **Trap sounds through `AudioManager`** — keeps one owner for audio, but gives no sense of
  distance, or would mean building a positional sound pool there for two props.

## Consequences

- **Easier:** a new trap kind is one motion script, one data file and one scene. Plates work
  with it unchanged.
- **Easier:** traps can be tested without a plate, and plates without real traps.
- **Harder:** each plate has to be linked to its traps when placed. An empty list logs a
  warning.
- **Accepted downside:** sound now has two homes. The rule is that sounds tied to a place in
  the world may be positional, and everything else goes through `AudioManager`.
- **Accepted downside:** enemies don't know about plates, so level designers must keep them
  off patrol routes.
