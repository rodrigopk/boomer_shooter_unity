# ADR-0018: Centralized Health lookup for damage resolution

- **Status:** Accepted
- **Date:** 2026-06-14

## Context

Damage is applied by finding a `Health` component on a body that was hit. Two
unrelated systems do this independently, each by hardcoding the child node name:

- `projectile.gd` — `body.get_node_or_null("Health") as Health`
- `enemy.gd` (melee hitbox) — the same expression

The literal `"Health"` is a string contract duplicated across systems. If a future
actor scene renames, re-parents, or nests its Health node, damage **fails silently** —
the projectile despawns and nothing takes damage, with no error to surface the break.
The repo already prefers typed access and decoupling (ADR-0002), so a duplicated,
stringly-typed structural assumption is a fragility worth removing now that the core is
stable.

## Decision

We will add a single static resolver to `health.gd` and route every Health lookup
through it:

```gdscript
static func of(body: Node) -> Health:
    return body.get_node_or_null("Health") as Health
```

The `"Health"` node-name assumption now lives in exactly one place. `projectile.gd` and
`enemy.gd` call `Health.of(body)` instead of repeating the lookup. The return stays
statically typed as `Health`, so callers keep null-checking exactly as they do today.

## Alternatives considered

- **Duck-typed `take_damage` contract** (`if body.has_method("take_damage"): body.take_damage(...)`)
  — removes the structural assumption entirely and is the most decoupled option, but loses
  the static `Health` type at the call site and pushes a `take_damage` method onto every
  damageable body. Deferred: noted as the path to take **if** enemy/actor scene structure
  later diversifies enough to justify it.
- **`@export var health: Health` on each hittable** — explicit, but the hit *body* is
  discovered at collision time (it is not a node the projectile/enemy can pre-wire), so an
  export does not fit the lookup-on-collision flow.
- **Status quo (inline lookups)** — rejected: keeps the silent-failure fragility and the
  duplicated string contract.

## Consequences

- **Benefit:** the node-name assumption is defined once; a rename is a one-line change, not
  a hunt across systems.
- **Benefit:** static typing and existing null-check call sites are preserved — minimal,
  low-risk change.
- **Neutral:** still name-based under the hood; this reduces fragility rather than removing
  the structural coupling entirely. The duck-typed contract remains available later without
  blocking this step.
- **Downside:** a tiny indirection — readers must know `Health.of` exists rather than seeing
  the raw `get_node_or_null` inline.
