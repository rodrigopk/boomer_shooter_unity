# ADR-0016: AudioManager autoload + sound-stub architecture

- **Status:** Accepted
- **Date:** 2026-06-12

## Context

Week 4's brief includes "sound stubs" — the wiring for audio feedback on key game
events, with placeholder (or silent) sounds for the MVP. The project has **zero audio
infrastructure today**: no `AudioStreamPlayer` nodes, no audio buses, no sound assets.

The decision is *where* sound playback lives and *how* it is triggered, under two
constraints:

1. **Decoupling via signals and an `event_bus` autoload (ADR-0002).** Audio is a
   cross-cutting concern that reacts to game events from many systems (combat,
   objective, run-state). It should subscribe to events, not be called directly by each
   emitter.
2. **No new mechanics (post-Week-2 scope rule).** "Sound stubs" is wiring, not new
   gameplay. We should reuse the EventBus signals that already exist rather than grow
   the signal surface for audio.

The complete current EventBus signal set is: `enemy_died(enemy)`,
`player_health_changed(current, max)`, `player_mana_changed(current, max)`,
`active_spell_changed(spell)`, `objective_activated()`, `level_exit_reached()`,
`player_died()`.

## Decision

We will add a new **`AudioManager` autoload** (`scripts/autoload/audio_manager.gd`,
`extends Node`), registered in `project.godot` `[autoload]` after `GameState`.

- On `_ready` it creates a child `AudioStreamPlayer` and subscribes to **existing
  EventBus signals only**: `enemy_died`, `player_died`, `objective_activated`,
  `level_exit_reached`, and `player_health_changed`.
- Each handler calls a private `_play(cue_name: String)`. For `player_health_changed`
  it plays a **hit** cue only when health **decreased** versus a tracked `_last_health`
  (so passive mana-independent health regen / no-op emissions don't ping, and the death
  transition is owned by `player_died`).
- `_play` logs the cue via `Log.write` and plays the assigned stub stream if one exists.
  For the MVP the streams are unassigned/silent — the **hook points are real, the audio
  is a stub**. Upgrading to real SFX later is assigning streams, not changing structure.

We will **not** add new EventBus signals for audio in this iteration (no `spell_cast`,
no `projectile_hit`). Casting and projectile-impact SFX can be added later by
introducing those signals and subscribing in `AudioManager`, with no change to the
emitters' contracts.

## Alternatives considered

- **Per-actor `AudioStreamPlayer3D` nodes on player/enemies/projectiles.** Gives
  positional audio, but scatters audio responsibility across many scenes, duplicates
  wiring, and couples each actor scene to sound. Contradicts the centralized,
  signal-driven approach of ADR-0002. Rejected for the MVP (revisit if 3D-positional
  audio becomes a goal).
- **Add `spell_cast` / `projectile_hit` EventBus signals now.** Would give richer
  feedback (cast and impact are satisfying cues), but grows the signal surface for a
  stub feature and brushes against the "no new mechanics" rule. Deferred — the upgrade
  path is documented above and cheap. Rejected for now.
- **No autoload; play sounds inline where events occur.** Re-introduces the tight
  coupling ADR-0002 exists to prevent. Rejected.

## Consequences

- **Benefit:** A single, testable owner of audio that reacts to the existing signal
  bus; `_play` can be spied in GUT without a real audio device, and signal→cue mapping
  is unit-tested.
- **Benefit:** Adding real SFX later is data (assign streams) or a small, well-contained
  signal addition — no structural change.
- **Benefit:** Honors scope discipline — no gameplay change, no new signals this week.
- **Downside / accepted cost:** A new autoload increases the always-loaded singleton
  count (now five). Justified: audio is genuinely global and cross-cutting, matching the
  bar set in CLAUDE.md for autoload ownership.
- **Downside:** No positional/3D audio and no cast/impact cues in the MVP; both are
  noted as deliberate, reversible deferrals.
