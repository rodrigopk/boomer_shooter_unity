# Design: Adopting lavish-axi for presented docs & Godot-editor tutorials

- **Date:** 2026-06-04
- **Status:** Design — awaiting implementation plan
- **Topic:** Incorporate `lavish-axi` as the presentation layer for (A) documentation
  generated for human review and (B) Godot-editor tutorials.

## Goal

Use `lavish-axi` (installed globally; CLI at `/opt/homebrew/bin/lavish-axi`) so that:

1. **Whenever Claude generates documentation whose purpose is to be reviewed/decided
   on by the human**, it is presented as a rich, annotatable HTML artifact via lavish —
   not just plain markdown.
2. **Godot-editor step-by-step instructions** (the numbered hand-offs Claude already
   produces, since the agent cannot drive the Godot visual editor) become persistent,
   richly-formatted HTML **tutorials that live in `docs/`**.

## Background: what lavish-axi is

A local CLI for human↔agent collaboration on HTML artifacts. The agent generates a
self-contained HTML file; `lavish-axi <file>` serves it via a local Express server and
opens it in the browser; the human annotates elements / selected text and queues
feedback; the agent retrieves that feedback via `lavish-axi poll <file>`.

Relevant facts (from `lavish-axi` help and playbooks):

- Default artifact location is `.lavish/` in the current working directory.
- Commands: `lavish-axi <file>` (open/resume), `lavish-axi poll <file>` (wait for
  feedback), `lavish-axi end <file>` (end session), `lavish-axi stop` (shut down the
  background server; also self-stops when idle), `lavish-axi playbook <id>`,
  `lavish-axi design` (CDN design-system snippet).
- Playbook ids: `diagram`, `table`, `comparison`, `plan`, `diff`, `input`, `slides`.
- **No design system is auto-injected** — artifacts stay portable and render identically
  when opened directly without lavish running. Lavish recommends a Tailwind v4 + DaisyUI
  v5 CDN snippet but explicitly says to match the project's existing conventions first.
- Asset rule: referenced images/CSS/fonts/scripts must be copied next to the HTML file
  and referenced with **relative** paths (never root-prefixed with `/`).

## Decisions (settled during brainstorming)

| # | Decision | Choice |
|---|----------|--------|
| 1 | When to use lavish for review docs | **Always** for docs whose purpose is human review/decision (plans, design specs, ADRs, comparisons, reports). Trivial replies stay in the terminal. |
| 2 | HTML vs markdown for review docs | **Markdown is canonical and committed; HTML is ephemeral.** Render to a gitignored scratch dir, run the lavish review loop, fold feedback back into the markdown. |
| 3 | Tutorial source of truth | **Commit portable HTML.** The HTML is the deliverable; no separate markdown source. |
| 4 | Styling | **Self-contained inline CSS** — a small light retro theme, no CDN, no external requests. Used for *both* workflows so everything looks consistent and renders offline. |
| 5 | How to encode the adoption | **ADR + guidance doc + CLAUDE.md** (plus `.gitignore` and `docs/INDEX.md` updates). |
| 6 | First deliverable | **Scaffold the system AND ship one real example tutorial** to validate the theme/workflow end-to-end. |

## Two workflows

### A. Ephemeral review surfaces

For plans, design specs, ADRs, comparisons, reports — anything generated *for the human
to review or decide on*.

- The **markdown in the repo remains the canonical, committed source of truth.**
- Claude renders a lavish HTML artifact into **`.lavish/`** (gitignored), runs
  `lavish-axi .lavish/<name>.html`, then `lavish-axi poll` to collect annotations, and
  **folds the feedback back into the canonical markdown.** The HTML is throwaway.
- Pick the matching playbook (`plan`, `comparison`, `diff`, `input`, etc.) for guidance.
- **Fallbacks:** if `lavish-axi` is unavailable, or the human is not at a browser, Claude
  falls back to plain markdown and says so. Trivial one-line answers stay in the terminal
  — lavish is for *artifacts*, not every reply.

### B. Godot-editor tutorials

For the numbered editor hand-offs Claude produces (per `CLAUDE.md`'s division of labor:
the agent owns text, the human owns the Godot 3D editor).

- The **HTML is the deliverable**: self-contained portable HTML committed under
  **`docs/tutorials/`**.
- Openable directly in a browser, or via `lavish-axi docs/tutorials/<name>.html` when the
  human wants to annotate and send feedback for revisions.
- Each tutorial uses the shared self-contained retro theme and contains concrete,
  numbered steps with exact node types, menu paths, property names, and values (same bar
  the current text hand-offs meet), structured visually (step cards, callouts).
- Future-friendly for screenshots: images live next to the HTML and are referenced with
  relative paths.

## Shared self-contained theme

A single copy-paste `<style>` block (light retro theme — system/monospace display font,
muted palette, step cards, callout boxes, tables) kept in the guidance doc as the source
to copy from. Constraints:

- All CSS **inline in the document** (or a sibling `.css` referenced relatively); **no
  CDN / no external network requests**.
- Must render correctly when the file is opened directly (file://) and when served by
  lavish.

## Files to create / change

| File | Action | Purpose |
|------|--------|---------|
| `docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md` | create (`Proposed`) | Record the decision, alternatives, consequences. Human Accepts. |
| `docs/tooling/lavish-axi.md` | create | How-to: when to reach for lavish, the A/B workflows, command cheat-sheet, asset-path rules, and the shared CSS theme snippet to copy. |
| `docs/tutorials/` | create dir | Home for committed tutorial HTML. |
| `docs/tutorials/<first-example>.html` | create | One real example tutorial (e.g. "Add a Camera3D to the Player") proving the theme + workflow. |
| `CLAUDE.md` | edit | Short rule: review docs are presented via lavish (markdown canonical, HTML ephemeral); editor tutorials are committed HTML in `docs/tutorials/`. |
| `docs/INDEX.md` | edit | Add ADR-0008 to the ADR table; add Tooling + Tutorials pointers. |
| `.gitignore` | edit/create | Ignore `.lavish/`. |

## ADR-0008 framing

- **Context:** Need a richer human-review loop for generated docs, and a durable home for
  Godot-editor tutorials (the agent cannot drive the editor, so it hands off instructions).
- **Decision:** Adopt `lavish-axi` as the presentation layer with the A/B split above;
  markdown stays canonical for review docs, committed portable HTML for tutorials; one
  self-contained retro CSS theme; no CDN.
- **Alternatives considered:** plain markdown only (status quo; weaker review loop);
  commit rendered HTML for *everything* (sync/maintenance burden); Tailwind+DaisyUI CDN
  (offline-fragile, link rot for committed docs).
- **Consequences:** new external CLI dependency (`lavish-axi`); `.lavish/` scratch dir
  gitignored; ongoing upkeep of the self-contained theme; review docs require a browser
  for the full annotate loop (with markdown fallback).

## Out of scope

- Cross-platform / non-macOS concerns (MVP is macOS-only).
- Auto-generation of screenshots inside tutorials (theme leaves room for them; not built
  now).
- Any change to how plans/ADRs/specs are *authored* in markdown — only how they are
  *presented* for review.
