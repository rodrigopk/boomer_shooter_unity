# ADR-0036: Damage kinds on `Health`, and one owner for the player's screen effects

- **Status:** Accepted
- **Date:** 2026-12-25

## Context

Trap hits show blood at the player's screen edges. The approved
[plan](../plans/player-damage-screen-effects.md) extends this to all damage the player takes,
with a different look for cuts, Lightning and falls.

- Whatever draws the effect must know what kind of damage landed.
- `Health.damaged` carries only the amount and the attacker. Falls and traps both have a null
  attacker, and so does a projectile whose shooter has died, so the kind can't be worked out from
  the attacker.
- Damage reaches the player from four scripts: `enemy.gd`, `projectile.gd`, `player.gd` and
  `trap.gd`. `cone_area.gd` would be a fifth if an enemy ever cast a cone.
- Today `Trap.strike()` starts the effect itself. Repeating that in every source is easy to forget,
  and a forgotten one fails silently.

## Decision

**1. `Health` owns a small `DamageKind` enum:** `CUT`, `SHOCK` and `IMPACT`. A kind says how a hit
looks. It never changes how much damage is dealt.

**2. `Health.take_damage()` gets an optional last argument, `kind`, defaulting to `CUT`.** `Health`
stores it as `last_damage_kind` before emitting `damaged`, as it already does with `death_frames`.
The signal keeps its arguments, so current callers and listeners stay valid.

**3. `SpellData` gets a `damage_kind` export,** which projectiles and cones pass on. A new spell
picks its kind in its `.tres` file (ADR-0004).

**4. One component on the player, `ScreenDamage`, owns every screen damage effect.** It listens to
the player's `Health.damaged`. Damage sources never start a screen effect themselves. `Bleeding`
keeps only the enemy effects that follow trap hits.

## Alternatives considered

- **Each source starts its own effect** — leaves `Health` alone, but repeats the same check in every
  source, and a new source would silently show nothing.
- **A `DamageInfo` resource in place of the arguments** — the cleanest if hits gain more properties,
  such as knockback. For one extra value it means changing every caller, listener and test.
- **A third argument on `damaged`** — more direct than a stored value, but GDScript listeners must
  accept every argument, so each existing one would need changing.
- **Working the kind out from the attacker** — fails for falls, traps and dead shooters.

## Consequences

- **Easier:** a new damage source shows blood without any extra work.
- **Easier:** a new look is one enum value and one image.
- **Harder:** `Health`, which every actor shares, now carries a value that only affects looks.
- **Accepted downside:** `last_damage_kind` is only reliable while handling `damaged`. Reading it
  later may return a newer hit's kind. This is documented where it is declared.
- **Accepted downside:** `take_damage()` reaches four arguments. If a fifth is ever needed, move to
  `DamageInfo` instead.
