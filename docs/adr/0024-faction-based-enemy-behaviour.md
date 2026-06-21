# ADR-0024: Faction-based enemy behaviour

- **Status:** Accepted
- **Date:** 2026-06-21

## Context

Every enemy is currently hard-wired to the player. Each AI state
(`chase_state.gd`, `strafe_state.gd`, `reposition_state.gd`, `flee_state.gd`)
calls `enemy.get_player()` and engages whenever the player is within
`detection_range`. There is no notion of teams, enemies never interact with one
another, and they have no behaviour outside combat — they simply stop moving
when no player is in range. Damage also carries no attacker identity:
`Health.take_damage(amount)` (ADR-0018) has no `source`, so an actor cannot know
*who* hit it.

We want enemies organised into **factions** whose relationships drive behaviour:

- **Factions (initial set):** `PLAYER` (the player only), `GOBLINOID` (the melee
  chaser), `CULTIST` (the ranged caster).
- **Relationships:** a faction is **FRIENDLY** to itself; `PLAYER` is **HOSTILE**
  to both others; `GOBLINOID` and `CULTIST` are **NEUTRAL** to each other.
- **Hostile** → attack on sight (clear line-of-sight within range) or when
  attacked by a member of another faction. A character never turns hostile on its
  own faction.
- **Neutral** → ignore each other but avoid standing near one another.
- **Friendly** → assist each other in combat, and *socialize* (stand together a
  couple of seconds) when not in combat and no hostile is near.
- **Out of combat**, characters cycle between **patrolling**, **socializing**,
  and brief **idle** pauses.

Forces and constraints:

- ADR-0021 keeps the `StateMachine`/`State` base **generic** — enemy specifics
  must not leak into it. New behaviour must be expressed as concrete states.
- ADR-0004 favours data-driven content; ADR-0002 favours signal/`event_bus`
  decoupling over direct cross-node calls.
- There is **no navmesh / `NavigationAgent3D`**; movement is direct velocity.
  "Patrol the room's greatest length" therefore has no room geometry to query.
- This is **post-MVP** and changes a core AI assumption, so it warrants a record.

## Decision

We will introduce a **faction system** and shift enemy AI from "always engage the
player" to a **perception-gated** model with a non-combat life cycle.

**1. Faction model.** A new `class_name Factions` static helper (NOT an autoload)
holds `enum Faction { PLAYER, GOBLINOID, CULTIST }`, `enum Relation { FRIENDLY,
NEUTRAL, HOSTILE }`, a single `RELATIONS` matrix (the whole table visible in one
place), and static `relation(a, b)` / `is_hostile` / `is_friendly` / `is_neutral`.
Same faction always resolves to `FRIENDLY`. Each actor carries a `faction`
(`EnemyData.faction` for enemies; a constant on the player) and joins a
per-faction group on `_ready` so perception can enumerate candidates cheaply,
reusing the existing group-discovery pattern.

**2. Perception-driven targeting + non-combat life (extends ADR-0021).** Enemies
acquire a target via `find_nearest_hostile()` — the nearest member of a hostile
faction within `detection_range` with clear LOS (reusing `has_line_of_sight_to`),
throttled to every N physics frames. Combat states target `enemy.get_target()`
instead of `get_player()`, and de-aggro back to a non-combat state when the target
is lost/dead/out of range past a grace period. New concrete states —
`IdleState`, `PatrolState`, `SocializeState` — provide the out-of-combat cycle.
Patrol endpoints come from an **auto-probe** at spawn: raycasts along a fan of
directions pick the longest unobstructed line through the spawn point (no editor
wiring, no navmesh). Friendly **assist** and socialize handshakes use new
`event_bus` signals (ADR-0002); **neutral-avoid** is separation steering in the
non-combat states. New tunables on `EnemyData` default to `0`/empty so un-tuned
enemies degrade gracefully, matching the existing convention.

**3. Damage-source attribution (extends ADR-0018).** `Health.take_damage` gains an
optional `source: Node = null` and the `damaged` signal becomes
`damaged(amount, source)`. The default keeps every existing caller valid. The
three damage deliverers — `projectile.gd`, `cone_area.gd`, and enemy melee — pass
the owning actor, so an attacked character can aggro a *hostile* attacker (never
its own faction). The cause travels with the effect; a parallel `event_bus`
signal can be layered later if other systems need it.

Delivery is **phased**: (1) factions + perception + aggro-gating + de-aggro +
damage source; (2) patrol + idle; (3) socialize + neutral-avoid + friendly-assist.

## Alternatives considered

- **`FactionData` resources + relationship matrix (data-driven, per ADR-0004)** —
  rejected for now: with three structural factions the relationships are clearer
  as one in-code matrix than scattered across `.tres` files, and we don't yet need
  designer-tuned or per-level relationships. Revisit if faction count grows.
- **A `Factions` autoload singleton** — rejected: it owns no mutable state, only
  pure lookups, so a static helper avoids expanding what an autoload owns (an
  ADR-worthy change in itself) for no benefit.
- **A new `event_bus` `actor_damaged(victim, amount, source)` signal instead of a
  `take_damage` parameter** — rejected as the primary channel: it creates two
  parallel paths that fire on every hit and can drift out of sync. The param keeps
  cause and effect together; a bus signal remains available as a later add-on.
- **`NavigationAgent3D` / navmesh for patrol & socialize** — rejected for this
  change: the project has no navigation baked and adding it is its own
  architectural decision. Auto-probing the longest clear axis matches "greatest
  length of the room" with a one-time cost and no editor work.
- **Author patrol paths with editor-placed `Marker3D`/`Path3D`** — rejected as the
  default: it pushes per-enemy editor wiring onto the human for every patroller.
  Auto-probe is self-contained; markers can be added later for hand-authored paths.

## Consequences

**Easier:**

- Enemies behave like inhabitants of a world, not player-seeking missiles:
  factions ignore, assist, or fight one another by relationship, and live a
  patrol/idle/socialize cycle out of combat.
- Adding behaviour is additive — new concrete states under the unchanged ADR-0021
  base; adding a faction is one enum entry plus a matrix row.
- Damage now knows its source, unlocking retaliation, kill-credit, and future
  threat logic.

**Harder / accepted downsides:**

- The AI is meaningfully more complex: multiple non-combat states, a perception
  scan, target acquisition/de-aggro, and inter-actor handshakes to reason about.
- Perception adds per-frame work (mitigated by throttling and faction groups); it
  is the only real runtime cost introduced.
- Changing the `damaged` signal signature touches every emitter and its tests
  (e.g. `test_health.gd`) in one coordinated change.
- Auto-probed patrol is emergent — a straight line between two extremities, not a
  hand-authored route; it can look mechanical and won't trace complex rooms.
- The in-code relationship matrix means a new faction or a tuning change is a code
  edit, not a data edit — a deliberate trade against ADR-0004 for current clarity.

---

> **Status values:** `Proposed` · `Accepted` · `Rejected` ·
> `Superseded by ADR-XXXX` · `Deprecated`.
> Once an ADR is `Accepted`, its body is immutable — the only edit allowed is
> updating the Status line. To reverse a decision, write a new ADR.
