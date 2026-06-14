# ADR-0019: Prefer editor-assigned `@export` node references over name lookups

- **Status:** Accepted
- **Date:** 2026-06-14

## Context

`door.gd` controls a child mesh by looking it up with a hardcoded name:

```gdscript
var mesh := get_node_or_null("DoorMesh")
if mesh != null:
    mesh.visible = false
    if "use_collision" in mesh:
        mesh.set("use_collision", false)
```

The name `"DoorMesh"` is a string contract between the script and the human-built scene.
Renaming the mesh in the editor silently breaks door opening. This is the same class of
fragility as ADR-0018, but here the target node *is* a fixed child the scene author can
wire ahead of time — unlike a hit body discovered at collision time. Our division of
labor (CLAUDE.md) already has the human owning scene wiring, so an editor-assigned
reference is a natural fit.

This ADR sets the general preference; the door is the first application.

## Decision

We will reference fixed, scene-authored child nodes via an editor-assigned `@export`
property rather than a name-based `get_node_or_null`. For the door:

```gdscript
@export var door_mesh: Node3D
```

The human assigns `door_mesh` in the Door scene (handed off as numbered editor steps).
`door.gd` operates on that reference and null-checks it once. The
`set("use_collision", …)` reflection stays as-is — CSG collision is a dynamic property
with no static accessor — but the *node reference* it acts on is now robust to renames.

This applies to fixed scene children a script depends on. It does **not** replace
group-based discovery (`get_first_node_in_group("player")`), which remains the right tool
for runtime-discovered actors (ADR-0002), nor in-scene `$Child` access where the script
owns its own scene's structure.

## Alternatives considered

- **`@export var door_mesh_path: NodePath` + `get_node(door_mesh_path)`** — also
  editor-wired, but adds an indirection and a resolve step versus a direct typed `Node3D`
  reference; no benefit here.
- **Keep the name lookup but centralize the string** (à la ADR-0018) — works for the
  collision-time case where there is no node to pre-wire, but for a fixed scene child the
  `@export` is strictly better: the editor surfaces a broken reference instead of failing
  silently at runtime.
- **Status quo** — rejected: silent breakage on rename.

## Consequences

- **Benefit:** renaming the mesh node can no longer silently break the door; a missing
  assignment is visible in the editor and as a null at a known check.
- **Benefit:** establishes a consistent, low-fragility convention for fixed scene-child
  dependencies going forward.
- **Downside:** requires a one-time editor hand-off to assign the export; an unassigned
  export is a possible (but loud, null-checked) misconfiguration.
- **Scope note:** intentionally narrow — does not change group-based actor discovery or
  in-scene `$Child` access.
