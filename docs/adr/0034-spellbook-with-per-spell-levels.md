# ADR-0034: Spellbook with per-spell levels, replacing wands and the bag

- **Status:** Accepted
- **Date:** 2026-12-25

## Context

ADR-0023 gave the player one random wand at a time, with limited charges, a quality tier
and a 30-second draw cooldown. We now want the player to own fire, ice and lightning from
the start, switch freely, cast without limits, and improve each spell by using it.

- Wand quality has only two accuracy values: 8° of drift (Defective) or none. The new
  model needs steps between them.
- Charges and the draw cooldown were what limited casting. Without them, only each
  spell's fire rate does.
- Ice Cone deals a tick on every button press. Charges made that cost something; with
  unlimited casts, rapid tapping would give unlimited damage.
- A drift of 8° is obvious on a bolt but barely visible on a 40° cone.
- Projectiles know which spell they carry. Cones do not, so cone damage cannot currently
  be credited to a spell.

## Decision

We will replace the wand and bag model with a **spellbook**.

- **`SpellBook`**, a node on the Player, replaces `BagOfHolding`. It holds the ordered
  spell list and each spell's progress, handles the `1`/`2`/`3` keys, awards experience,
  and gives the active spell to `SpellCaster`.
- **`SpellProgress`**, a `RefCounted` like `Wand` was, holds one spell's experience and
  derives its level and drift from a single constants table. `SpellData` stays an
  immutable template shared with enemies.
- **Levels change accuracy only.** Damage and fire rate are the same at every level.
- **Experience equals the hit's damage, doubled when the hit kills.** Only damage dealt by
  the player's own spells counts.
- **Damage is credited through the event bus.** Projectiles and cones emit
  `spell_damage_dealt(spell, source, amount, lethal)`. `Health` does not learn about spells.
- **One recovery timer covers all spells**, cone ticks included. Neither tapping nor
  switching spells can beat the fire rate.
- **Progress lasts for one run.** It lives on the Player, so restarting resets it.

`Wand`, `WandQuality`, `BagOfHolding`, `DroppedWand` and their signals are removed. This
ADR supersedes ADR-0023. The wand drawn on screen stays (ADR-0022).

## Alternatives considered

- **Keep `Wand` with infinite charges and a level in place of quality.** Smallest diff, but
  leaves names and concepts (bag, spent, drop) that no longer mean anything.
- **Store progress on `SpellData`.** Those resources are shared with enemies and cached by
  Godot, so progress would leak between runs and into enemy casts.
- **Store progress in `GameState`.** Useful once a run spans several levels, but there is
  only one level today and it would need explicit reset code.
- **Add a spell argument to `Health.take_damage` and its signals.** Would couple every
  actor's health to the magic system.
- **Scale damage with level too.** Makes levels feel stronger, but compounds with
  accuracy and makes difficulty harder to tune. Can be added to the table later.

## Consequences

- Players can always pick the right spell. The scarcity and scavenging of ADR-0023 are gone.
- The game probably gets easier as a run goes on; bot playtests (ADR-0030) will measure it.
- Adding a spell means adding a `SpellData` resource, a list entry and a key binding.
- When a run spans several levels, progress will have to move off the Player node.
- Early casts miss often by design. If that frustrates, the drift table is the thing to tune.
