# ADR-0023: Wand & bag-of-holding weapon model

- **Status:** Superseded by ADR-0034
- **Date:** 2026-06-18

## Context

The current weapon model (ADR-0012, ADR-0013) is a fixed spell inventory: the player
carries every spell at once in `SpellCaster.spells`, switches between them with the `1`/`2`
keys, and pays a per-cast cost from a regenerating **mana** pool tracked on `game_state.gd`.
Spell tuning lives in `SpellData` `.tres` resources (ADR-0004).

We want a different feel — scarcity-driven, roguelike. The player should not hoard spells;
they should hold **one wand at a time**, drawn at random from an "infinite bag of holding",
each wand carrying a finite number of charges and a quality tier. Running dry should create
real tension and force the player to either wait on the bag or scavenge wands dropped in the
level. This is a deliberate gameplay-feel decision, not a refactor for its own sake.

Several forces pull on the design:

- **Wand identity is ephemeral and stateful.** A wand is a *spell + quality + remaining
  charges*. The same `SpellData` (e.g. Firebolt) can appear as a Regular wand, a Superior
  wand, or a Defective wand, each with different effective damage / charges / accuracy. So
  per-instance state must live somewhere other than the shared, immutable `SpellData`
  resource.
- **Wands move between owners.** A held wand can be dropped into the world (becoming a
  pickup) and later picked back up. Its charge count and quality must travel with it.
- **Mana no longer exists.** The whole `try_spend_mana` / `player_mana_changed` /
  regen path (ADR-0013) becomes dead weight — charges replace mana as the cast-limiting
  resource, and they are per-wand, not a global pool.
- **A new cast archetype.** Ice Cone is an area beam, not a travelling projectile. The
  weapon model must accommodate more than one cast behaviour without forking the data schema
  into subclasses.
- **Scope discipline (macOS-only MVP, programmer art).** We want the smallest set of new
  concepts that delivers the feel: no new autoload, no `.tres` proliferation for tiers, and
  reuse of the existing `Projectile.spawn` factory (ADR-0020), `Health.of` resolver
  (ADR-0018), interact pattern (`objective_switch.gd`, ADR-0014) and signal bus (ADR-0002).

## Decision

We will replace the mana-gated fixed inventory with a **bag-of-holding wand model**:

**1. A `Wand` runtime instance (not a node, not a resource).** `scripts/data/wand.gd`
(`class_name Wand extends RefCounted`) holds `spell: SpellData`, `quality: int`, and
`charges: int`, and derives `effective_damage()`, `accuracy_drift()`, `is_spent()`, and
`display_name()`. Being a plain `RefCounted` object, a wand can be held by the bag, carried
by a dropped-wand pickup, and inspected by the HUD without scene coupling. `SpellData`
stays the immutable, shared template; the `Wand` carries the per-instance mutable state.

**2. Quality as an enum + code constants, not resources.** `scripts/data/wand_quality.gd`
(`class_name WandQuality`) defines `enum { REGULAR, SUPERIOR, DEFECTIVE }` plus the tuning
table: spawn weights (0.85 / 0.05 / 0.10), damage multipliers, charge ranges (Regular
20–50, Superior fixed at the 50 max, Defective 20–50 with reduced damage), and accuracy
drift in radians (0 for Regular/Superior, non-zero for Defective). There are exactly three
fixed tiers with simple numeric modifiers; an enum + one constants table keeps the whole
tuning surface in one readable place.

**3. A `cast_type` discriminator on `SpellData`.** `SpellData` gains
`enum CastType { PROJECTILE, CONE }`, a `cast_type` field, and cone parameters
(`cone_range`, `cone_angle_deg`, `cone_tick_interval`). `mana_cost` is removed. Casting
branches on `cast_type` rather than introducing `SpellData` subclasses — projectiles keep
the existing `Projectile.spawn` path; cones use a new parallel `ConeArea.spawn` factory.

**4. `ConeArea`, a sibling of `Projectile`.** `scenes/spells/cone_area.gd` is an `Area3D`
with a static `spawn(from, dir, range, angle, damage, color, lifetime := 0.0)` factory
mirroring `Projectile.spawn` (ADR-0020) and damaging via `Health.of` (ADR-0018). It has two
modes: `lifetime <= 0` is a **caller-owned persistent beam** (the player holds the fire
button; `SpellCaster` re-aims it to the muzzle each frame, consumes one charge every
`cone_tick_interval`, and frees it on release or when charges run out); `lifetime > 0` is a
**self-expiring burst** for enemy casts.

**5. `BagOfHolding`, a player-owned lifecycle component.**
`scenes/player/bag_of_holding.gd` (`class_name BagOfHolding extends Node`) owns the held
wand and the draw cooldown. The `draw_wand` action (**R**) draws a fresh random wand subject
to a 30s cooldown; switching wands drops the outgoing wand into the world **iff it still has
charges** (spent wands are destroyed), and dropped wands are capped at 20 via FIFO eviction
using a `"dropped_wands"` group + monotonic order stamp. Picking up a dropped wand
(`scenes/items/dropped_wand.gd`, an `Area3D` reusing the `interact`/E pattern from
`objective_switch.gd`) replaces the held wand **without** touching the bag cooldown. The bag
pushes the active wand into `SpellCaster` via `set_wand(wand)`; `SpellCaster` keeps the cast
logic and decrements charges, fizzling (a viewmodel wiggle + smoke) when the wand is spent.

**6. Mana is removed entirely, superseding ADR-0013.** `game_state.gd` loses
`current_mana` / `max_mana` / regen / `try_spend_mana`; `EventBus` loses
`player_mana_changed` and gains `held_wand_changed`, `wand_charges_changed`,
`bag_cooldown_changed`, and `spell_fizzled`. The HUD swaps the mana readout for a wand-name
+ quality + charge display and a bag-cooldown progress bar.

**7. Enemies cast one fixed spell, no mana.** `EnemyData` gains a `spell: SpellData` field;
`enemy.gd` `fire_at()` spawns via the same `Projectile.spawn` / `ConeArea.spawn` factories at
baseline (Regular) damage. Enemies have no mana and no wand rotation — they keep their
existing per-spell **recharge** (`EnemyData.attack_cooldown`, gated in `RepositionState`) so
they cannot spam.

## Alternatives considered

- **Quality / spell archetypes as `.tres` resources** — the most data-driven option and
  consistent with ADR-0004, but for three fixed tiers with scalar modifiers it adds files and
  indirection (a `WandQualityData` loader, three resources) for tuning that is just as
  editable as a single constants table. Rejected as speculative generality for the MVP.
- **Keep `SpellData` mutable / store charges on `SpellData`** — would corrupt the shared
  template (every Firebolt wand would share one charge counter) and break the
  resource-as-immutable-template assumption (ADR-0004). Rejected; the per-instance `Wand`
  object exists precisely to hold this state.
- **`SpellData` subclasses per cast archetype (`ProjectileSpell`, `ConeSpell`)** — cleaner
  polymorphism in theory, but Godot resource subclassing complicates `@export`/inspector
  wiring and the data-driven authoring flow for a two-case branch. A `cast_type` enum is
  simpler and localizes the branch to the caster. Revisit only if archetypes proliferate.
- **A `DropRegistry` autoload for the 20-wand FIFO cap** — a new singleton (ADR-worthy in its
  own right) for a concern a node group + order stamp already covers. Rejected to avoid
  autoload creep.
- **Keep mana alongside charges** — two overlapping cast-limiting resources would muddy the
  feel and the HUD; charges fully replace mana for the player. Rejected.

## Consequences

- **Benefit:** weapon identity becomes ephemeral and scarcity-driven — the intended feel —
  while per-instance state lives cleanly on `Wand`, leaving `SpellData` an immutable template
  (ADR-0004 preserved).
- **Benefit:** reuses existing seams — `Projectile.spawn` (ADR-0020), `Health.of` (ADR-0018),
  the interact pattern (ADR-0014), and the signal bus (ADR-0002); no new autoload.
- **Benefit:** one `cast_type` branch unlocks the Ice Cone archetype and any future
  non-projectile spell without a schema fork.
- **Benefit:** player and enemy casting share the same projectile/cone factories, so a wand
  spell and an enemy spell stay visually and mechanically consistent.
- **Trade-off / downside:** **ADR-0013 is superseded** — mana, its regen loop, and
  `player_mana_changed` are removed; any doc, test, or tuning that referenced mana must be
  updated. `try_spend_mana` is gone from the `SpellCaster` cast path.
- **Downside:** `Wand` introduces a non-node runtime object the team must keep in mind when
  reasoning about state ownership (bag → caster, bag → dropped pickup → bag). Mitigated by
  keeping all lifecycle transitions inside `BagOfHolding`.
- **Downside:** the persistent caller-owned `ConeArea` beam is a new lifecycle (re-aimed each
  frame, freed on release) distinct from fire-and-forget projectiles; the `lifetime`
  parameter keeps the enemy burst case from needing a second class.
- **Neutral:** dropped-wand persistence is in-scene only (cleared on level reload), consistent
  with the rest of the level lifecycle; no save/serialization is introduced.
