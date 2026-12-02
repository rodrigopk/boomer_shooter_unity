# ADR-0008: Use lavish-axi for presented docs and editor tutorials

- **Status:** Superseded by ADR-0029
- **Date:** 2026-06-04

## Context

The agent regularly produces two kinds of output for the human: (1) documentation meant
to be reviewed and decided on — plans, design specs, ADRs, comparisons, reports — and
(2) step-by-step Godot **editor** instructions, because the agent cannot drive Godot's
visual editor (see the division of labor in `CLAUDE.md`). Plain markdown in the terminal
gives a weak review loop (no targeted annotation) and editor hand-offs are transient chat
text with no durable, richly-formatted home.

`lavish-axi` is installed globally (`/opt/homebrew/bin/lavish-axi`). It serves a
self-contained agent-generated HTML file in a local browser, lets the human annotate
elements / selected text, and returns that feedback to the agent via a poll loop. It
injects no design system, so artifacts stay portable.

## Decision

We will adopt **`lavish-axi` as the presentation layer**, with two workflows sharing one
**self-contained inline CSS theme (no CDN, no external requests)**:

- **A — Review surfaces:** for any doc generated for human review/decision, the **markdown
  stays canonical and committed**; the agent renders an **ephemeral** HTML artifact into a
  gitignored `.lavish/` scratch dir, runs the lavish annotate/poll loop, and folds feedback
  back into the markdown. Trivial replies stay in the terminal; markdown is the fallback
  when lavish or a browser is unavailable.
- **B — Editor tutorials:** Godot-editor instructions are authored as **committed portable
  HTML** under `docs/tutorials/`, openable directly or via lavish for feedback.

The how-to lives in `docs/tooling/lavish-axi.md`; a rule in `CLAUDE.md` makes it the
default.

## Alternatives considered

- **Plain markdown only (status quo)** — no targeted annotation loop and no durable,
  formatted home for editor tutorials.
- **Commit rendered HTML for everything (including review docs)** — duplicates the
  canonical markdown and creates a sync/maintenance burden for transient artifacts.
- **Lavish's recommended Tailwind v4 + DaisyUI v5 CDN** — fast to author but requires a
  network to render and is prone to link rot for committed reference docs; rejected in
  favor of a self-contained theme.

## Consequences

- New external CLI dependency (`lavish-axi`); contributors need it installed for the full
  review loop (markdown fallback otherwise).
- A gitignored `.lavish/` scratch dir holds ephemeral artifacts.
- We maintain one self-contained CSS theme (`docs/tutorials/_theme.css`) instead of
  relying on a CDN — slightly more CSS upkeep, but offline-stable and portable.
- Review docs get a real annotate/decide loop; editor tutorials get a durable, consistent,
  richly-formatted home.

---

> **Status values:** `Proposed` · `Accepted` · `Rejected` ·
> `Superseded by ADR-XXXX` · `Deprecated`.
> Once an ADR is `Accepted`, its body is immutable — the only edit allowed is
> updating the Status line. To reverse a decision, write a new ADR.
