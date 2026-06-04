---
name: ADR System and Documentation Index
status: implemented
created: 2026-06-04
---

# ADR System and Documentation Index

## Goal

Introduce **Architecture Decision Records (ADRs)** to capture significant
architectural decisions — their context, the choice made, alternatives, and
consequences — as an append-only history. Add a single documentation **index**
to read before non-trivial changes, and wire CLAUDE.md so the agent probes the
human to create an ADR whenever an architectural decision is being made.

This plan also establishes that **project plans live in `docs/plans/`**.

## Decisions (resolved during brainstorming)

- **Index location:** a single `docs/INDEX.md` is the source of truth. It lists
  the core docs *and* holds the live ADR table. Updated on every ADR
  create/status change.
- **Probe style:** the agent flags an ADR-worthy decision, waits for human
  confirmation, drafts it as `Proposed`, human Accepts. Matches the existing
  Propose → Review → Implement loop.
- **Template depth:** Lean Nygard.
- **Backfill:** seed ADRs for decisions already baked into the project
  (including Godot 4.x + typing, macOS-only, and GUT — all promoted in).
- **Status values:** `Proposed`, `Accepted`, `Rejected`,
  `Superseded by ADR-XXXX`, `Deprecated`.
- **Plans:** project plans live in `docs/plans/` (this file). CLAUDE.md will
  document this.

## Target layout

```
docs/
  INDEX.md                          # read before non-trivial changes (core docs + ADR table)
  plans/
    adr-system-and-docs-index.md    # this plan
  adr/
    README.md                       # how/when to write an ADR
    template.md                     # copy to start a new ADR
    0001-projectile-magic-combat-not-hitscan.md
    0002-signals-and-event-bus-for-decoupling.md
    0003-retro-rendering-via-project-settings.md
    0004-data-driven-content-via-resources.md
    0005-godot-4x-and-statically-typed-gdscript.md
    0006-macos-only-mvp-target.md
    0007-gut-for-testing.md
```

## ADR conventions

- **File naming:** `NNNN-kebab-case-title.md`, zero-padded 4 digits, sequential,
  numbers never reused.
- **Template fields (Lean Nygard):** Title, Status, Date, Context, Decision
  ("We will…"), Alternatives considered, Consequences (good + bad).
- **Immutability:** an Accepted ADR body is immutable. The only post-acceptance
  edit is flipping the `Status` line (e.g. `Superseded by ADR-0009`). Reversing
  a decision means writing a *new* ADR, not editing the old one.
- **Status lifecycle:** `Proposed` → `Accepted` → optionally
  `Superseded by ADR-XXXX` or `Deprecated`. `Rejected` records a decision that
  was considered and declined.

## `docs/INDEX.md` structure

1. **Core docs to read first** — ARCHITECTURE, GAME_DESIGN, MVP_TIMELINE,
   DEV_SETUP, each with a one-line description.
2. **Architecture Decision Records** — a live table
   (`# | Title | Status | Date`), one row per ADR, kept in sync on every
   create/status change.
3. **Plans** — pointer to `docs/plans/`.

## Backfill ADRs (all `Accepted`, dated 2026-06-04)

1. **0001** — Projectile/magic combat, not hitscan
2. **0002** — Decoupling via signals + `event_bus` autoload
3. **0003** — Retro look via project settings (low-res viewport, `viewport`
   stretch, `Nearest` filter, billboard `Sprite3D`)
4. **0004** — Data-driven content via typed `Resource` `.tres` files
5. **0005** — Godot 4.x + statically-typed GDScript
6. **0006** — macOS-only MVP target
7. **0007** — GUT for testing (TDD)

## CLAUDE.md changes

- **New section `## Architecture Decision Records (ADRs)`** defining:
  - What counts as architectural (trigger list): new/changed autoload, change
    to cross-system communication pattern, new core pattern/component/resource
    schema, rendering/retro-look approach change, adding a third-party
    addon/dependency, decisions expensive to reverse.
  - What does *not* trigger an ADR: bug fixes, value tuning, renames, adding
    content that follows an existing pattern.
  - Probe behavior: agent flags the decision, waits for confirmation, drafts as
    `Proposed`, human Accepts; creating/accepting an ADR requires updating
    `docs/INDEX.md`.
- **Pointer near the top / in "How we work"** to read `docs/INDEX.md` before
  non-trivial changes.
- **Plans location:** state that project plans are saved in `docs/plans/`.

## Implementation steps (await confirmation before running)

1. Create `docs/adr/` with `template.md` and `README.md`.
2. Write the 7 backfill ADRs (0001–0007).
3. Create `docs/INDEX.md` with core-docs list + populated ADR table + plans
   pointer.
4. Edit `CLAUDE.md`: add the ADR section, the INDEX pointer, and the
   `docs/plans/` convention.
5. Verify all internal links resolve.

## Open / future considerations

- Whether `docs/plans/` should also get its own index file (deferred — not
  requested).
- Relationship to the global Obsidian Plans vault: superseded for this project
  by the local `docs/plans/` convention.
