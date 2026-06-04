---
name: Lavish-AXI Adoption for Presented Docs & Editor Tutorials
status: implemented
created: 2026-06-04
---

# Lavish-AXI Adoption Implementation Plan

> **For agentic workers:** This is a documentation-only change (markdown / HTML /
> ADR). There is no GDScript and nothing GUT can test, so tasks use concrete
> "do this, verify this" steps rather than the test-first TDD structure. Steps use
> checkbox (`- [ ]`) syntax for tracking. Implement task-by-task with a commit per task.

**Goal:** Adopt `lavish-axi` as the presentation layer so (A) docs generated for human
review are shown as annotatable HTML artifacts (markdown stays canonical, HTML is
ephemeral) and (B) Godot-editor instructions become persistent, self-contained HTML
tutorials committed under `docs/tutorials/`.

**Architecture:** Two workflows sharing one self-contained retro CSS theme (no CDN, no
external requests). Workflow A renders ephemeral artifacts into a gitignored `.lavish/`
scratch dir for the annotate/poll loop, then feedback is folded back into the canonical
markdown. Workflow B commits portable HTML tutorials. The adoption is recorded as
ADR-0008, a how-to guidance doc, and a CLAUDE.md rule.

**Tech Stack:** `lavish-axi` CLI (installed at `/opt/homebrew/bin/lavish-axi`), plain
self-contained HTML + inline CSS, Markdown docs.

**Source spec:** `docs/superpowers/specs/2026-06-04-lavish-axi-adoption-design.md`

---

## File structure

| File | Action | Responsibility |
|------|--------|----------------|
| `.gitignore` | modify | Ignore the `.lavish/` scratch dir. |
| `docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md` | create | Record the decision (status `Proposed` → human Accepts). |
| `docs/tooling/lavish-axi.md` | create | How-to: when to use lavish, A/B workflows, command cheat-sheet, asset rules, and the shared CSS theme to copy. |
| `docs/tutorials/_theme.css` | create | The single shared self-contained retro theme stylesheet. |
| `docs/tutorials/add-camera3d-to-player.html` | create | First real example tutorial, proving the theme + workflow. |
| `CLAUDE.md` | modify | Add a "Presenting docs & tutorials" rule under "How we work". |
| `docs/INDEX.md` | modify | Add ADR-0008 row; add Tooling + Tutorials pointers. |

**Note on the shared theme:** tutorials reference `_theme.css` with a relative path
(`<link rel="stylesheet" href="_theme.css">`) so the stylesheet is authored once and the
files render identically opened directly (`file://`) or served by lavish. The same CSS is
inlined into ephemeral Workflow-A artifacts (which live alone in `.lavish/`). The guidance
doc holds the canonical copy to paste.

---

## Task 0: Branch

- [ ] **Step 1: Create a working branch** (repo starts on `main`)

```bash
git checkout -b docs/lavish-axi-adoption
```

- [ ] **Step 2: Confirm clean start**

Run: `git status`
Expected: on branch `docs/lavish-axi-adoption`, only the untracked design spec from
brainstorming (`docs/superpowers/specs/2026-06-04-lavish-axi-adoption-design.md`) present, the spec created by superpower (`docs/superpowers/specs/2026-06-04-lavish-axi-adoption-design.md`) and the update for the docs index (`docs/INDEX.md`).

- [ ] **Step 3: Commit the design spec**

```bash
git add docs/superpowers/specs/2026-06-04-lavish-axi-adoption-design.md
git commit -m "docs: add lavish-axi adoption design spec"
```

---

## Task 1: Gitignore the scratch dir

**Files:** Modify `.gitignore`

- [ ] **Step 1: Append a lavish section to `.gitignore`**

Add at the end of the file:

```gitignore

# === Lavish-AXI ephemeral review artifacts (docs/tooling/lavish-axi.md) ===
.lavish/
```

- [ ] **Step 2: Verify the rule works**

Run: `mkdir -p .lavish && touch .lavish/probe.html && git status --porcelain .lavish ; rm -rf .lavish`
Expected: no output (the `.lavish/` path is ignored).

- [ ] **Step 3: Commit**

```bash
git add .gitignore
git commit -m "chore: gitignore .lavish/ scratch dir"
```

---

## Task 2: Shared self-contained theme stylesheet

**Files:** Create `docs/tutorials/_theme.css`

- [ ] **Step 1: Create `docs/tutorials/_theme.css`** with this exact content

```css
/* Lavish-AXI shared theme — self-contained, no external requests.
   Light retro "boomer shooter" vibe: parchment ground, oxblood accent,
   monospace display. Used by committed tutorials and (inlined) by
   ephemeral review artifacts. See docs/tooling/lavish-axi.md. */
:root {
  --bg: #f4ecd8;
  --panel: #fbf6e9;
  --ink: #2b2723;
  --muted: #6b6256;
  --accent: #7a1f1f;
  --accent-soft: #e8d3c4;
  --line: #cdbfa3;
  --note: #2f5d50;
  --warn: #8a5a00;
  --mono: ui-monospace, "SF Mono", "Cascadia Code", Menlo, Consolas, monospace;
}
* { box-sizing: border-box; }
body {
  margin: 0;
  padding: 2rem 1rem 4rem;
  background: var(--bg);
  color: var(--ink);
  font: 16px/1.6 var(--mono);
  display: flex;
  justify-content: center;
}
main { width: 100%; max-width: 760px; min-width: 0; }
header.doc {
  border-bottom: 3px double var(--accent);
  padding-bottom: 1rem;
  margin-bottom: 1.5rem;
}
header.doc h1 {
  margin: 0 0 .25rem;
  font-size: 1.6rem;
  letter-spacing: .02em;
  color: var(--accent);
  text-transform: uppercase;
}
.meta { color: var(--muted); font-size: .85rem; }
h2 {
  font-size: 1.15rem;
  margin: 2rem 0 .75rem;
  border-left: 4px solid var(--accent);
  padding-left: .6rem;
}
p { margin: .6rem 0; }
a { color: var(--accent); }
code, kbd { font-family: var(--mono); }
kbd {
  background: var(--accent-soft);
  border: 1px solid var(--line);
  border-radius: 3px;
  padding: .05em .4em;
  font-size: .85em;
  white-space: nowrap;
}
ol.steps { list-style: none; counter-reset: step; padding: 0; margin: 0; }
ol.steps > li {
  counter-increment: step;
  position: relative;
  background: var(--panel);
  border: 1px solid var(--line);
  border-radius: 6px;
  padding: 1rem 1rem 1rem 3.2rem;
  margin: 0 0 1rem;
  min-width: 0;
}
ol.steps > li::before {
  content: counter(step);
  position: absolute;
  left: .9rem;
  top: 1rem;
  width: 1.6rem;
  height: 1.6rem;
  background: var(--accent);
  color: var(--bg);
  border-radius: 50%;
  display: grid;
  place-items: center;
  font-size: .9rem;
  font-weight: bold;
}
.callout {
  border-left: 4px solid var(--note);
  background: #eaf1ee;
  padding: .6rem .9rem;
  margin: 1rem 0;
  border-radius: 0 4px 4px 0;
}
.callout.warn { border-left-color: var(--warn); background: #f6edda; }
.callout .label {
  display: block;
  font-size: .75rem;
  text-transform: uppercase;
  letter-spacing: .05em;
  color: var(--muted);
  margin-bottom: .2rem;
}
table { border-collapse: collapse; width: 100%; margin: 1rem 0; }
th, td { border: 1px solid var(--line); padding: .4rem .6rem; text-align: left; }
th { background: var(--accent-soft); }
footer.doc {
  margin-top: 2.5rem;
  padding-top: 1rem;
  border-top: 1px solid var(--line);
  color: var(--muted);
  font-size: .8rem;
}
```

- [ ] **Step 2: Commit**

```bash
git add docs/tutorials/_theme.css
git commit -m "feat(docs): add shared self-contained tutorial theme"
```

---

## Task 3: First example tutorial

**Files:** Create `docs/tutorials/add-camera3d-to-player.html`

This validates the theme + Workflow B end-to-end with a real editor task drawn from
`CLAUDE.md`'s own example (adding a `Camera3D` to the `Player`).

- [ ] **Step 1: Create `docs/tutorials/add-camera3d-to-player.html`** with this exact content

```html
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Tutorial — Add a Camera3D to the Player</title>
  <link rel="stylesheet" href="_theme.css">
</head>
<body>
<main>
  <header class="doc">
    <h1>Add a Camera3D to the Player</h1>
    <p class="meta">Godot 4.x editor task · est. 3 min · macOS</p>
  </header>

  <p>
    The agent owns text; the Godot 3D editor is yours. This tutorial walks you through
    giving the <code>Player</code> a first-person camera. Follow the numbered steps in
    the editor.
  </p>

  <div class="callout">
    <span class="label">Before you start</span>
    Open the <code>Player</code> scene (<code>res://scenes/player/player.tscn</code> or
    wherever it lives) so its node tree is visible in the <strong>Scene</strong> panel.
  </div>

  <h2>Steps</h2>
  <ol class="steps">
    <li>In the <strong>Scene</strong> panel, right-click the <code>Player</code> node →
      <kbd>Add Child Node</kbd>.</li>
    <li>In the search box type <code>Camera3D</code>, select it, then click
      <kbd>Create</kbd>.</li>
    <li>With the new <code>Camera3D</code> selected, open the <strong>Inspector</strong>
      and set <strong>Transform → Position → Y</strong> to <code>1.6</code> (roughly eye
      height).</li>
    <li>Leave <strong>Transform → Rotation</strong> at <code>0, 0, 0</code> so the camera
      looks straight ahead down −Z.</li>
    <li>Save the scene: <kbd>Cmd</kbd> + <kbd>S</kbd>.</li>
  </ol>

  <div class="callout warn">
    <span class="label">Verify</span>
    Press <kbd>F6</kbd> to run the current scene. You should see the world from eye
    height. If the view is at the floor, re-check the camera's <strong>Position → Y</strong>.
  </div>

  <h2>What you changed</h2>
  <table>
    <tr><th>Node</th><th>Property</th><th>Value</th></tr>
    <tr><td>Camera3D</td><td>Transform → Position → Y</td><td>1.6</td></tr>
    <tr><td>Camera3D</td><td>Transform → Rotation</td><td>0, 0, 0</td></tr>
  </table>

  <footer class="doc">
    Generated as a Lavish-AXI tutorial. To give feedback, run
    <code>lavish-axi docs/tutorials/add-camera3d-to-player.html</code>, annotate, then the
    agent collects it with <code>lavish-axi poll</code>.
  </footer>
</main>
</body>
</html>
```

- [ ] **Step 2: Verify it renders standalone (no network)**

Run: `open docs/tutorials/add-camera3d-to-player.html`
Expected: opens in the default browser, fully styled (parchment background, numbered step
cards, oxblood headings) with no broken styles — proving the relative `_theme.css` link and
zero external dependencies.

- [ ] **Step 3: Verify it loads in lavish**

Run: `lavish-axi docs/tutorials/add-camera3d-to-player.html`
Expected: lavish serves and opens the tutorial in the browser. Then shut down:
`lavish-axi end docs/tutorials/add-camera3d-to-player.html` (and `lavish-axi stop` if no
other sessions).

- [ ] **Step 4: Commit**

```bash
git add docs/tutorials/add-camera3d-to-player.html
git commit -m "docs(tutorials): add 'Add a Camera3D to the Player' example"
```

---

## Task 4: Guidance doc

**Files:** Create `docs/tooling/lavish-axi.md`

- [ ] **Step 1: Create `docs/tooling/lavish-axi.md`** with this exact content

````markdown
# Tooling: Lavish-AXI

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
````

- [ ] **Step 2: Verify internal links resolve**

Run: `ls docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md docs/tutorials/add-camera3d-to-player.html docs/tutorials/_theme.css`

> **Ordering note:** ADR-0008 (Task 5) may not exist yet when this task runs. If you are
> doing tasks in order, this link check fully passes after Task 5. The tutorial and theme
> links must resolve now.

- [ ] **Step 3: Commit**

```bash
git add docs/tooling/lavish-axi.md
git commit -m "docs(tooling): add lavish-axi how-to guidance"
```

---

## Task 5: ADR-0008

**Files:** Create `docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md`

- [ ] **Step 1: Create the ADR** (status `Proposed`) with this exact content

```markdown
# ADR-0008: Use lavish-axi for presented docs and editor tutorials

- **Status:** Proposed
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
```

- [ ] **Step 2: Commit**

```bash
git add docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md
git commit -m "docs(adr): add ADR-0008 lavish-axi for presented docs and tutorials (Proposed)"
```

---

## Task 6: Wire into CLAUDE.md and docs/INDEX.md

**Files:** Modify `CLAUDE.md`, `docs/INDEX.md`

- [ ] **Step 1: Add a rule to `CLAUDE.md`** — insert a new subsection at the end of the
  `## How we work` section (after the existing "Scope discipline" paragraph), with this
  exact text:

```markdown

### Presenting docs & editor tutorials (lavish-axi)

We present output through **`lavish-axi`** (see `docs/tooling/lavish-axi.md`,
[ADR-0008](docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md)):

- **Docs for your review/decision** (plans, design specs, ADRs, comparisons, reports):
  markdown stays canonical and committed; the agent renders an **ephemeral** HTML artifact
  into the gitignored `.lavish/`, runs the lavish annotate/poll loop, and folds feedback
  back into the markdown. Trivial replies stay in the terminal; fall back to markdown when
  lavish or a browser isn't available.
- **Godot-editor instructions** are authored as **committed self-contained HTML tutorials**
  in `docs/tutorials/`, using the shared `_theme.css` (no CDN).
```

- [ ] **Step 2: Add the ADR-0008 row to the ADR table in `docs/INDEX.md`** — append after
  the ADR-0007 row:

```markdown
| [0008](adr/0008-lavish-axi-for-presented-docs-and-tutorials.md) | Use lavish-axi for presented docs and editor tutorials | Proposed | 2026-06-04 |
```

- [ ] **Step 3: Add Tooling + Tutorials pointers to `docs/INDEX.md`** — insert a new
  section after the "Plans" section:

```markdown

## Tooling

| Doc | What it covers |
|-----|----------------|
| [tooling/lavish-axi.md](tooling/lavish-axi.md) | Presenting docs for review and authoring editor tutorials with `lavish-axi`. |

## Tutorials

Self-contained Godot-editor tutorials (committed HTML) live in
[`tutorials/`](tutorials/). See `docs/tooling/lavish-axi.md` for how they're authored.
```

- [ ] **Step 4: Verify all internal links resolve**

Run: `ls docs/tooling/lavish-axi.md docs/tutorials/_theme.css docs/tutorials/add-camera3d-to-player.html docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md`
Expected: all four paths exist.

- [ ] **Step 5: Commit**

```bash
git add CLAUDE.md docs/INDEX.md
git commit -m "docs: wire lavish-axi rule into CLAUDE.md and INDEX"
```

---

## Task 7: Human acceptance of ADR-0008

ADR status changes are human-driven (per `CLAUDE.md`). This task is a **hand-off**, not an
agent edit.

- [ ] **Step 1:** Human reviews ADR-0008 and the new tutorial in the browser.
- [ ] **Step 2:** On acceptance, flip the ADR `Status` line from `Proposed` to `Accepted`
  and update the matching row in `docs/INDEX.md` (`Proposed` → `Accepted`) in the same
  change, then commit:

```bash
git add docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md docs/INDEX.md
git commit -m "docs(adr): accept ADR-0008 lavish-axi adoption"
```

---

## Final verification

- [ ] `git status` is clean on branch `docs/lavish-axi-adoption`.
- [ ] `open docs/tutorials/add-camera3d-to-player.html` renders fully styled with no
  network.
- [ ] Every internal markdown link added resolves (`docs/INDEX.md`, `CLAUDE.md`, the ADR,
  the guidance doc).
- [ ] `.lavish/` is gitignored (`git check-ignore .lavish/x` prints the path).

## Self-review (done while writing this plan)

- **Spec coverage:** all six spec decisions map to tasks — #1/#2 (Workflow A) → Tasks 4 & 6
  + `.gitignore` Task 1; #3 (commit HTML tutorials) → Task 3; #4 (self-contained theme) →
  Task 2; #5 (ADR + guidance + CLAUDE.md) → Tasks 4–6; #6 (scaffold + one example) →
  Task 3. Out-of-scope items remain out.
- **Placeholders:** none — full file contents are inline.
- **Name consistency:** `_theme.css`, `.lavish/`, `docs/tutorials/`,
  `add-camera3d-to-player.html`, and `0008-lavish-axi-for-presented-docs-and-tutorials.md`
  are used identically across all tasks and the spec.
- **Ordering caveat:** the Task 4 link-check to ADR-0008 only fully passes after Task 5;
  noted inline.
