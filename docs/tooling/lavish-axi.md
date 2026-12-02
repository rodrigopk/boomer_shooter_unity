# Tooling: Lavish-AXI

> **Superseded.** Presented docs and tutorials now go through Claude artifacts — see
> [claude-artifacts.md](claude-artifacts.md) and
> [ADR-0029](../adr/0029-claude-artifacts-for-presented-docs-and-tutorials.md). This page
> is kept as the record of the old workflow.

`lavish-axi` is the project's presentation layer for documentation meant for human
review and for Godot-editor tutorials. It is a local CLI that serves an agent-generated
**self-contained HTML** file in the browser and lets the human annotate elements / text
and send feedback, which the agent retrieves by polling.

- **Installed:** globally, at `/opt/homebrew/bin/lavish-axi` (macOS / Homebrew).
- **Decision of record:** [ADR-0008](../adr/0008-lavish-axi-for-presented-docs-and-tutorials.md).

## When to use it

| Situation | Use lavish? |
|-----------|-------------|
| A doc generated for the human to **review or decide on** (plan, design spec, ADR, comparison, report) | **Yes** — Workflow A. |
| A **Godot-editor instruction** hand-off | **Yes** — Workflow B (committed tutorial). |
| A trivial one-line answer or direct reply | No — terminal is fine. |
| `lavish-axi` unavailable, or human not at a browser | No — fall back to markdown and say so. |

## Workflow A — ephemeral review surfaces

Markdown in the repo stays the **canonical, committed source of truth.** The HTML is
throwaway.

1. Write / update the canonical markdown as usual.
2. Render a self-contained HTML artifact into `.lavish/` (gitignored). Inline the shared
   theme (below). Pick the matching playbook for structure:
   `lavish-axi playbook <plan|comparison|diff|input|table|diagram|slides>`.
3. Open it: `lavish-axi .lavish/<name>.html`.
4. Collect feedback: `lavish-axi poll .lavish/<name>.html`.
5. **Fold the annotations back into the canonical markdown.**
6. End the session: `lavish-axi end .lavish/<name>.html` (and `lavish-axi stop` when done).

## Workflow B — Godot-editor tutorials

The **HTML is the deliverable**, committed under `docs/tutorials/`.

1. Author a self-contained tutorial HTML in `docs/tutorials/<kebab-name>.html`.
2. Link the shared theme with a **relative** path: `<link rel="stylesheet" href="_theme.css">`.
3. Use concrete steps: exact node types, menu paths, property names, values — the same bar
   as a numbered text hand-off, structured as step cards + callouts.
4. For feedback, run `lavish-axi docs/tutorials/<name>.html`, then `lavish-axi poll`.
5. Commit the HTML (and any sibling assets).

See [`add-camera3d-to-player.html`](../tutorials/add-camera3d-to-player.html) for a worked
example.

## Asset rules (both workflows)

- **No CDN, no external network requests.** Everything renders offline / from `file://`.
- Images, fonts, extra CSS/JS live **next to** the HTML and are referenced with
  **relative** paths. Never prefix asset paths with `/` — root paths do not work under
  lavish's local server.

## Command cheat-sheet

| Command | Does |
|---------|------|
| `lavish-axi <file>` | Open / resume a session for `<file>`. |
| `lavish-axi poll <file>` | Wait for the human's feedback. |
| `lavish-axi end <file>` | End the session for `<file>`. |
| `lavish-axi stop` | Shut down the background server (self-stops when idle). |
| `lavish-axi playbook <id>` | Guidance for an artifact type (`diagram`, `table`, `comparison`, `plan`, `diff`, `input`, `slides`). |
| `lavish-axi design` | Lavish's recommended CDN design system — **not used here** (we use the self-contained theme). |

## Shared theme

Committed tutorials link `docs/tutorials/_theme.css`. Ephemeral Workflow-A artifacts
inline the same CSS (they live alone in `.lavish/`). The canonical copy is
`docs/tutorials/_theme.css` — copy it into a `<style>` block for inlined artifacts. It is
a self-contained light retro theme (parchment ground, oxblood accent, monospace display,
numbered step cards, note/warn callouts, tables) with **no external dependencies**.
