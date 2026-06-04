# Architecture Decision Records (ADRs)

This folder is the **append-only history of significant architectural decisions**
for the project: the context that forced each choice, the choice itself, the
alternatives, and the consequences we accepted. The value is the paper trail of
*why* — especially months later when the reasoning has been forgotten.

The live list of all ADRs (with current status) lives in
[`../INDEX.md`](../INDEX.md), not here.

## When to write one

Write an ADR when a decision is **architectural** — see the trigger list in
`CLAUDE.md` (e.g. adding/changing an autoload, changing a cross-system
communication pattern, introducing a new core pattern/component/resource schema,
changing the rendering approach, adding a third-party addon, or any choice that
is expensive to reverse). Do **not** write one for bug fixes, value tuning,
renames, or adding content that follows an existing pattern.

## How to write one

1. Copy [`template.md`](template.md) to `NNNN-kebab-case-title.md`, using the
   next free sequential number (zero-padded, 4 digits, never reused).
2. Fill in Context, Decision, Alternatives, Consequences. Start at
   `Status: Proposed`.
3. Once accepted, flip the Status line to `Accepted`.
4. **Update the ADR table in [`../INDEX.md`](../INDEX.md)** — every create or
   status change.

## Status lifecycle

- **Proposed** — drafted, not yet agreed.
- **Accepted** — agreed and in force.
- **Rejected** — considered and declined (kept for the record).
- **Superseded by ADR-XXXX** — replaced by a later decision.
- **Deprecated** — no longer relevant, not directly replaced.

## Immutability

An `Accepted` ADR body is immutable. The only post-acceptance edit is the Status
line. Reversing or revising a decision means writing a **new** ADR and marking
the old one `Superseded by ADR-XXXX`.
