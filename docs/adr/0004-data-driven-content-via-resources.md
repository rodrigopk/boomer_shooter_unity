# ADR-0004: Data-driven content via typed `Resource` files

- **Status:** Accepted
- **Date:** 2026-06-04

## Context

Enemies, spells, and similar tunable content have many parameters (damage,
speed, health, cooldowns, sprites). These values can be **hardcoded in scripts**
or stored as **data** separate from behaviour. Godot offers `Resource` — a
serializable data object saved as a `.tres` text file and backed by a typed
script — which is the engine-idiomatic way to model content as data.

## Decision

We will model tunable content as **Godot `Resource` files (`.tres`)** backed by
**typed scripts** (e.g. `SpellData`, `EnemyData`). Behaviour reads from the
resource. Adding new content should mean *creating a new `.tres` resource plus a
minor script tweak*, not editing hardcoded values across scripts.

## Alternatives considered

- **Hardcoded constants in scripts** — quick for one enemy, but every new piece
  of content means code edits, and tuning requires touching code rather than
  data.
- **External data files (JSON/CSV) loaded at runtime** — decouples data but
  loses Godot's typed editor integration, validation, and `.tres` tooling for no
  MVP benefit.

## Consequences

- Content authoring and balance tuning happen in data, not code; new enemies and
  spells are cheap to add.
- `.tres` files are text-editable, so the agent can create/edit them directly.
- Requires up-front typed `*Data` script schemas, and schema changes ripple to
  existing resources.
