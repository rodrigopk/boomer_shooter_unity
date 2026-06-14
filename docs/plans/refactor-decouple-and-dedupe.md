# Refactor — Decouple Fragile Bindings & Remove Duplication

> Status: **Proposed** · awaiting review.
> No new mechanics — this is consolidation of existing Week 1–4 systems only.

## Context

The mechanical core is complete and committed. With the core components in place we can
now consolidate. A review of all 18 production `.gd` scripts surfaced three classes of
issue: (A) **fragile couplings** — systems bound to other nodes by hardcoded name, which
fail *silently* when a node is renamed or re-parented; (B) **code duplication** that can
drift; (C) small **simplifications** for readability and convention-consistency.

This plan groups the work so the architectural items (which change cross-system contracts
or introduce a reusable pattern) are decided **before** any code is touched.

## Goal / Done when

- Damage no longer depends on a hardcoded `"Health"` child name scattered across systems.
- The door no longer reaches into a child by hardcoded name.
- Projectile spawning lives in **one** place, used by both the player and enemies.
- `health.gd` uses typed signal emission, consistent with the rest of the codebase.
- All existing GUT tests still pass; new behavior is covered TDD-first.

## Items needing an ADR decision first

Three items change a contract or introduce a reusable pattern, so per `CLAUDE.md` they
need a quick ADR sign-off before implementation:

| # | Change | Why it's architectural |
|---|--------|------------------------|
| **A1** | Centralize Health lookup (`Health.of(body)`) | Changes the cross-system **damage-resolution contract** shared by projectile + melee. |
| **A2** | Door references its mesh via `@export var door_mesh: Node3D` | Changes how a node is **wired** (editor-assigned vs. name lookup). |
| **B1** | A single projectile **spawn** helper | Introduces a new **reusable pattern** used by two systems. |

> **Decision needed:** confirm these three before coding. The rest (B2, B3, C1) are
> non-architectural cleanups and can proceed independently.

## Planned changes

### A. Fragile couplings

**A1 — Centralize the Health lookup.**
Today `projectile.gd:31` and `enemy.gd:107` each call
`body.get_node_or_null("Health") as Health`. A rename silently breaks damage. Add one
static resolver and route both call sites through it:

```gdscript
# health.gd
static func of(body: Node) -> Health:
    return body.get_node_or_null("Health") as Health
```

The hardcoded name now lives in exactly one place. (Open question below on whether to go
further to a duck-typed `take_damage` contract.)

**A2 — Door mesh via `@export`.**
`door.gd:16` looks up `get_node_or_null("DoorMesh")` by name and pokes `use_collision` via
string reflection. Replace the name lookup with an editor-assigned reference:

```gdscript
@export var door_mesh: Node3D
```

The human wires it in the scene (editor hand-off — numbered steps to follow). The
`set("use_collision", …)` reflection stays (CSG collision is a dynamic property), but the
node reference becomes robust.

### B. Duplication

**B1 — One projectile spawner.**
`enemy._fire_at()` (`enemy.gd:88-97`) and `spell_caster._do_cast()` (`spell_caster.gd:57-76`)
duplicate the same six steps. Extract a static factory on `Projectile`:

```gdscript
static func spawn(scene: PackedScene, from: Vector3, dir: Vector3,
                  speed: float, damage: int) -> Projectile
```

Both callers collapse to one line. Preserves the enemy's muzzle-height offset (passed as
`from`) and fixes the one untyped local in `enemy.gd:89` for free.

**B2 — HUD bar updates.**
`hud.gd` `_on_health_changed` / `_on_mana_changed` are near-identical. Extract
`_update_bar(bar, label, current, maximum)`. Non-architectural.

**B3 — Typed signals in `health.gd`.**
Replace `emit_signal("health_changed", …)` / `emit_signal("died")` with
`health_changed.emit(…)` / `died.emit()`, matching the rest of the codebase and making
signal-name typos a compile error. Non-architectural.

### C. Simplifications

**C1 — Tidy `enemy._physics_process`.**
The "stop horizontal + slide + return" block repeats 3× and `velocity.x/z = 0.0` 4×.
Compute a desired horizontal velocity once and fall through to a single `move_and_slide()`;
add a small `_stop_horizontal()` helper. Behavior-preserving.

## Resolved decision (A1)

**Centralized lookup** (`Health.of(body)`) — keeps static typing, puts the hardcoded name
in one place. The more decoupled duck-typed contract
(`if body.has_method("take_damage"): body.take_damage(...)`) is noted as the future path if
enemy scene structure later diversifies, but is **not** adopted now.

## Approach

- TDD-first per `CLAUDE.md`: extend `test_projectile`, `test_enemy`, `test_health`,
  `test_door`, and HUD coverage before/with each change.
- A2 requires an **editor hand-off** (assign `door_mesh` in the Door scene) — delivered as
  numbered steps / a tutorial, not done by the agent.
- Sequence: ADR sign-off (A1/A2/B1) → A1 → B1 → A2 → B3 → B2 → C1, running GUT after each.

## Out of scope

No new mechanics, no tuning changes, no rendering/look changes.
