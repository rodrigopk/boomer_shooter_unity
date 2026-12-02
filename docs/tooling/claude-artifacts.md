# Tooling: Claude artifacts

Claude artifacts are the project's presentation layer for documentation meant for human
review and for Godot-editor tutorials. The agent publishes an HTML page to a **private**
claude.ai URL with Claude Code's `Artifact` tool; the human reads it (desktop, tablet or
phone), leaves **comment threads** on it, and the agent reads and answers those threads
with the `ArtifactComments` tool.

- **Decision of record:** [ADR-0029](../adr/0029-claude-artifacts-for-presented-docs-and-tutorials.md)
  (supersedes [ADR-0008](../adr/0008-lavish-axi-for-presented-docs-and-tutorials.md), lavish-axi).
- **Install:** nothing. The tools are built into Claude Code sessions signed in to claude.ai.
- **Visibility:** every artifact starts private to the human. The agent never shares,
  unshares or makes one public; the human does that from claude.ai if they want to.

## When to use it

| Situation | Use an artifact? |
|-----------|------------------|
| A doc generated for the human to **review or decide on** (plan, design spec, ADR, comparison, report) | **Yes** — Workflow A. |
| A **Godot-editor instruction** hand-off | **Yes** — Workflow B (committed tutorial, then published). |
| A trivial one-line answer or direct reply | No — terminal is fine. |
| The `Artifact` tool isn't available in this session | No — fall back to markdown in the terminal and say so. |
| The content includes secrets, keys or credentials | No — keep it local. Artifacts are hosted on claude.ai. |

## Workflow A — review surfaces

Markdown in the repo stays the **canonical, committed source of truth.** The artifact is
a rendered view of it.

1. Write / update the canonical markdown as usual (e.g. `docs/plans/<name>.md`).
2. Render an HTML page into `.artifacts/<name>.html` (gitignored). Follow the Artifact
   tool's page contract: no `<!doctype>`/`<html>`/`<head>`/`<body>` wrapper, a `<title>`
   at the top, and all CSS inlined (paste `docs/tutorials/_theme.css` into a `<style>`
   block for the house look).
3. Publish it with the `Artifact` tool (`file_path: .artifacts/<name>.html`, an `icon`,
   a one-line `description`) and give the human the link.
4. The human comments on the page. To have the agent act on a thread, they **send it to
   Claude** (reply on the thread with *Send to Claude*, or mention `@claude`).
5. The agent reads the threads (`ArtifactComments` → `read`), **folds the feedback into
   the canonical markdown**, re-renders, and republishes to the **same URL** (same
   `file_path` in the same session, or `url` in a later one).
6. The agent replies on each thread with what changed, then resolves it. Threads that
   weren't sent to Claude stay open; the agent lists them for the human instead.
7. Approval is given in the conversation or in a comment. Only then does implementation
   start (plans and ADR drafts must go through this loop first — see `CLAUDE.md`).

## Workflow B — Godot-editor tutorials

The **committed HTML is the deliverable**, under `docs/tutorials/`. The artifact is how
the human reads it next to the editor and gives feedback.

1. Author a self-contained tutorial in `docs/tutorials/<kebab-name>.html` — a full HTML
   document that links the shared theme with a **relative** path:
   `<link rel="stylesheet" href="_theme.css">`. It must open offline from `file://`.
2. Use concrete steps: exact node types, menu paths, property names, values — the same bar
   as a numbered text hand-off, structured as step cards + callouts. End with the standard
   footer (see below).
3. Convert it to an artifact-ready page:

   ```sh
   python3 docs/tooling/artifact_page.py docs/tutorials/<kebab-name>.html
   ```

   This writes `.artifacts/<kebab-name>.html` (wrapper stripped, theme inlined) and prints
   any local assets the page embeds.
4. Publish `.artifacts/<kebab-name>.html` with the `Artifact` tool. Map each printed asset
   in `files`, e.g. `{"wall-texture-v2-reference.png": "docs/tutorials/wall-texture-v2-reference.png"}`.
   Give the human the link.
5. Feedback follows the Workflow A comment loop, but fixes go into the **committed** HTML
   first; then re-run step 3 and republish to the same URL.
6. Commit the HTML (and any sibling assets) when the human asks for a commit.

See [`add-camera3d-to-player.html`](../tutorials/add-camera3d-to-player.html) for a worked
example.

### Standard tutorial footer

```html
<footer class="doc">
  Godot-editor tutorial. The agent publishes it as a private Claude artifact for
  review; leave comments there and send them to Claude. See
  <code>docs/tooling/claude-artifacts.md</code>.
</footer>
```

## Asset rules (both workflows)

- **Committed tutorials:** no CDN, no external network requests. Images, fonts and extra
  CSS/JS live **next to** the HTML and are referenced with **relative** paths.
- **Published pages:** the artifact sandbox blocks external stylesheets (except Google
  Fonts) and all non-script requests to other hosts. Inline CSS, keep scripts inline, and
  publish images alongside the page via `files` (or embed them as `data:` URIs).
- The viewer blocks `alert()`/`confirm()`/`prompt()`, `window.print()` and download
  links — don't build tutorials that rely on them.

## Shared theme

`docs/tutorials/_theme.css` is the canonical house style: a self-contained light retro
theme (parchment ground, oxblood accent, monospace display, numbered step cards,
note/warn callouts, tables) with **no external dependencies**. Committed tutorials link
it; published pages inline it (`artifact_page.py` does this for tutorials). It is a
deliberate single light look, so it sets its own background and text colors and reads
the same in claude.ai's light and dark modes.

## Tool cheat-sheet

| Call | Does |
|------|------|
| `Artifact` (publish, `file_path`) | Create a private artifact, or republish one from this session. |
| `Artifact` (publish, `url` + `file_path`) | Republish to an existing artifact from a new session (read it first). |
| `Artifact` (`action: "read"`, `url`) | Read the live version before republishing it from a new session. |
| `ArtifactComments` (`action: "read"`, `url`) | List comment threads and whether each was sent to Claude. |
| `ArtifactComments` (`action: "reply"` / `"resolve"`) | Answer / close a thread that was sent to Claude. |
| `Artifact` (`action: "list"`) | Find earlier artifacts (yours, most recent first). |
