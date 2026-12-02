# ADR-0029: Use Claude artifacts for presented docs and editor tutorials (supersedes ADR-0008)

- **Status:** Accepted
- **Date:** 2026-12-02

## Context

[ADR-0008](0008-lavish-axi-for-presented-docs-and-tutorials.md) made `lavish-axi` the
presentation layer for two kinds of agent output: (A) docs for review/decision (plans,
ADRs, specs, comparisons) rendered as ephemeral HTML, and (B) Godot-editor tutorials
committed as self-contained HTML under `docs/tutorials/`. Feedback came back through
lavish's local annotate → `poll` loop.

That works, but it ties the review loop to a local CLI and a local browser session:

- `lavish-axi` is a Homebrew binary installed on one machine (`/opt/homebrew/bin`). Agent
  sessions on another machine (e.g. a Linux box) can't run the loop at all.
- The review surface only exists while the local server runs; a tutorial can't be opened
  on a phone or tablet next to the Godot editor, and nothing persists between sessions.
- Claude Code now ships a built-in **Artifact** tool: it publishes an HTML page to a
  private claude.ai URL, and viewers can leave **comment threads** on it that the agent
  reads, replies to and resolves (`ArtifactComments`). Republishing updates the same URL
  in place. That covers what we used lavish for, with no extra install.

Constraints that carry over: markdown stays canonical for review docs, tutorials stay
committed in the repo, and committed tutorials must still open offline from `file://`.

## Decision

We will replace `lavish-axi` with **Claude artifacts** (the Claude Code `Artifact` and
`ArtifactComments` tools) as the presentation and feedback layer for both workflows.

- **A — Review surfaces.** The markdown stays canonical and committed. The agent renders
  an HTML page into the gitignored `.artifacts/` dir and publishes it as a **private**
  artifact, giving the human the link. The human comments on the page; to have the agent
  act on a thread, they send it to Claude (reply with *Send to Claude* or mention
  `@claude`). The agent reads the threads, folds the feedback into the markdown,
  republishes to the **same URL**, replies on each thread with what changed, and resolves
  it. Trivial replies stay in the terminal; markdown is the fallback when the Artifact
  tool isn't available in a session.
- **B — Editor tutorials.** Godot-editor tutorials are still **committed** as
  self-contained HTML under `docs/tutorials/`, linking the shared `_theme.css` so they open
  offline. To present one, the agent converts it with
  `docs/tooling/artifact_page.py` (strips the document wrapper and inlines the theme, since
  the artifact page contract allows no external stylesheets and supplies its own
  skeleton), publishes the result as an artifact, and gives the human the link. Feedback
  follows the same comment loop, and fixes land in the committed HTML first, then are
  republished.

Artifacts start private to the human; the agent never changes who can see one.

The how-to lives in `docs/tooling/claude-artifacts.md`; `CLAUDE.md` makes it the default.

## Alternatives considered

- **Keep `lavish-axi` (status quo)** — works, but only on the machine where it's installed,
  only while a local server runs, and nothing survives the session.
- **Artifacts for tutorials only, lavish for review docs** — two feedback loops and two
  sets of instructions for the same job; no benefit that justifies the split.
- **Publish artifacts only, stop committing tutorial HTML** — the artifact would become
  the only copy of each tutorial, outside version control and unreadable offline.
- **Claude Docs (the editable-doc artifact type) for review docs** — good for prose people
  co-edit, but our canonical copy is markdown in git; a second editable copy would drift.

## Consequences

- No local CLI dependency for reviews; the loop works in any Claude Code session that has
  the Artifact tool, and the tutorial link opens on any device.
- Rendered pages leave the machine: they're hosted on claude.ai (private by default). Don't
  put secrets or credentials in a presented doc.
- Feedback is per-thread comments rather than lavish's element/selection annotations, and
  a thread must be sent to Claude before the agent can reply to or resolve it.
- `.lavish/` is replaced by a gitignored `.artifacts/` scratch dir.
- A small helper script (`docs/tooling/artifact_page.py`) must be kept working, and the
  shared `_theme.css` must stay free of external URLs so it inlines cleanly.
- Existing tutorials keep working unchanged as offline files; only their feedback footer
  changes. Historical plans and ADR-0008 still mention lavish and are left as the record.

---

> **Status values:** `Proposed` · `Accepted` · `Rejected` ·
> `Superseded by ADR-XXXX` · `Deprecated`.
> Once an ADR is `Accepted`, its body is immutable — the only edit allowed is
> updating the Status line. To reverse a decision, write a new ADR.
