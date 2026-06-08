# CLAUDE.md — Operating Guidelines

> Read this file at the start of every session. It defines **how we work together** on
> this project, not what to build (see `docs/` for that).

## Project at a glance

A retro first-person "boomer shooter" inspired by **Hexen** and **The Elder Scrolls:
Arena** — real-time 3D combat with a deliberately low-fidelity, software-rendered look.
Combat is **projectile- and magic-based (Hexen-style)**, not hitscan.

- **Engine:** Godot 4.x
- **Language:** GDScript (statically typed)
- **MVP target platform:** macOS only (cross-platform export comes later)
- **Art:** programmer art / placeholders only for the MVP

The human is an experienced software engineer but **new to game development**. Explain
game-specific concepts the first time they come up rather than assuming familiarity.

**Before any non-trivial change, read `docs/INDEX.md`** — it is the single index
of docs to read first and lists every Architecture Decision Record (ADR). It
points to `docs/GAME_DESIGN.md` (vision), `docs/ARCHITECTURE.md` (technical
design), `docs/MVP_TIMELINE.md` (the 4-week plan), and `docs/DEV_SETUP.md`
(macOS setup).

## Division of labor (most important section)

**The coding agent (Claude) owns all _text_:**
- GDScript files (`.gd`)
- Godot resource files (`.tres`) and other text-editable project config
- Documentation (`docs/`, `CLAUDE.md`)
- `project.godot` settings that are safe to edit as text

**The human owns the Godot 3D editor:**
- Wiring nodes together into scenes (`.tscn`)
- Building level geometry (CSG blockouts, etc.)
- Visual tuning (lighting, materials, camera placement)

Reason: the agent cannot reliably manipulate Godot's visual editor.

**When a task requires editor work, the agent must NOT attempt it.** Instead, produce
**clear, numbered, step-by-step instructions** for the human to follow, e.g.:

> 1. In the Scene panel, right-click `Player` → *Add Child Node* → `Camera3D`.
> 2. Select the new `Camera3D` and set its *Transform → Position → Y* to `1.6`.
> 3. Save the scene (`Cmd+S`).

Keep editor instructions concrete: exact node types, menu paths, property names, and
values.

## Architecture principles

1. **Data-driven design.** Enemies, spells, and other tunable content are Godot
   `Resource` files (`.tres`) backed by typed scripts (e.g. `SpellData`, `EnemyData`).
   Adding content should mean *creating a new resource + minor script tweak*, not
   hardcoding values.
2. **Decoupling via signals.** Use Godot signals and a global `event_bus` autoload
   singleton for cross-system communication. Avoid tight coupling between player,
   enemies, and UI.
3. **Reusable components.** Shared behavior like health/damage lives in component
   scripts (e.g. `health.gd`) that attach to any actor — player or enemy.
4. **Retro rendering via project settings**, not per-object shaders: low base viewport
   resolution, `viewport` stretch mode, and `Nearest` default texture filter, plus
   billboard `Sprite3D` enemies.
5. **Small, single-responsibility scripts** with static typing throughout.

## Architecture Decision Records (ADRs)

We capture significant architectural decisions as **ADRs** in `docs/adr/` — an
append-only record of the context, the choice, alternatives, and consequences.
The live list lives in `docs/INDEX.md`; the process is in `docs/adr/README.md`.

**The agent must probe the human to create an ADR whenever an architectural
decision is being made.** Treat a decision as architectural — and raise it —
when it involves any of:

- Adding, removing, or changing what an **autoload singleton** owns.
- Changing a **cross-system communication pattern** (e.g. signals vs. direct
  calls, the `event_bus`).
- Introducing a **new core pattern, reusable component, or data-resource schema**
  (e.g. a new `*Data` resource type).
- Changing the **rendering / retro-look approach** (resolution, stretch mode,
  texture filtering, billboard vs. mesh).
- Adding a **third-party addon or external dependency**.
- Any choice that is **expensive to reverse** or that a future contributor would
  ask "why was it done this way?".

Do **not** raise an ADR for bug fixes, value tuning, renames, or adding content
that follows an existing pattern.

**Workflow:** the agent flags the decision as ADR-worthy and waits for the human
to confirm; on confirmation it drafts the ADR as `Proposed` (copying
`docs/adr/template.md`); the human Accepts. **Creating or changing the status of
an ADR requires updating the ADR table in `docs/INDEX.md`** in the same change.

## Plans

Project plans live in `docs/plans/`. When asked to create a plan, save it there
(and add it to the Plans table in `docs/INDEX.md`), then stop and wait for
confirmation before implementing.

## GDScript conventions

- `snake_case` for variables and functions; `PascalCase` for class names and node
  names; `ALL_CAPS` for constants.
- **Static typing everywhere:** `var hp: int = 100`, typed function signatures and
  returns. Use `class_name` for reusable types.
- **Prefer signals over direct cross-node calls.**
- **One responsibility per script.** Keep files short and readable.
- Document non-obvious game-dev concepts inline with brief comments (the human is new to
  gamedev).
- **Use `Log.write("message")` instead of `print()`** for any diagnostic output. The
  `Log` autoload mirrors messages to `boomer-shooter-game/logs/game.log` (gitignored,
  debug-only) so the agent can read them directly without copy-paste.

## Testing (TDD)

Use TDD as a core methodology whenever feasible.

- Single-responsibility scripts should have **all of their public methods tested**.
- **Avoid fragile tests** for things that change a lot (e.g. menu UI layout).
- Framework: **GUT** (Godot Unit Test), run from the command line. See `docs/DEV_SETUP.md`
  for install and run instructions.

## How we work

1. **Propose** — the agent explains *what* it plans to change and *why* before editing,
   especially for anything outside the immediate scope of the request.
2. **Review** — the human reviews and acknowledges.
3. **Implement** — the agent makes the text changes; editor work is handed off as
   numbered instructions.
4. **Commit only on explicit approval** — the agent must not `git commit` any changes
   without the human explicitly asking. Code edits can be made and tested first;
   committing is a separate, human-triggered step.

**Scope discipline:** no new mechanics after Week 2 (see `docs/MVP_TIMELINE.md`).
Weeks 3–4 assemble and tune what already works.

### Presenting docs & editor tutorials (lavish-axi)

We present output through **`lavish-axi`** (see `docs/tooling/lavish-axi.md`,
[ADR-0008](docs/adr/0008-lavish-axi-for-presented-docs-and-tutorials.md)):

- **Docs for your review/decision** (plans, design specs, ADRs, comparisons, reports):
  markdown stays canonical and committed; the agent renders an **ephemeral** HTML artifact
  into the gitignored `.lavish/`, runs the lavish annotate/poll loop, and folds feedback
  back into the markdown. Trivial replies stay in the terminal; fall back to markdown when
  lavish or a browser isn't available.
- **ADR drafts and plans MUST always be presented via lavish before implementation
  begins.** After writing the markdown, immediately render it, open it with `lavish-axi`,
  and poll for feedback. Do not proceed to code until the human has approved via lavish.
- **Godot-editor instructions** are authored as **committed self-contained HTML tutorials**
  in `docs/tutorials/`, using the shared `_theme.css` (no CDN).
