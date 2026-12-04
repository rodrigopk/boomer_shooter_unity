# CLAUDE.md — Operating Guidelines

> Read this file at the start of every session. It defines **how we work together** on
> this project, not what to build (see `docs/` for that).

## Project at a glance

A retro first-person "boomer shooter" inspired by **Hexen** and **The Elder Scrolls:
Arena** — real-time 3D combat with a deliberately low-fidelity, software-rendered look.
Combat is **projectile- and magic-based (Hexen-style)**, not hitscan.

- **Engine:** Godot 4.x (currently 4.6, GL Compatibility renderer)
- **Language:** GDScript (statically typed)
- **MVP target platform:** macOS only (cross-platform export comes later)
- **Art:** pixel art authored in Aseprite, forced to the DawnBringer 32 palette
  (ADR-0027, ADR-0028); placeholders remain where no art exists yet

The human is an experienced software engineer but **new to game development**. Explain
game-specific concepts the first time they come up rather than assuming familiarity.

**Before any non-trivial change, read `docs/INDEX.md`** — it is the single index
of docs to read first and lists every Architecture Decision Record (ADR). It
points to `docs/GAME_DESIGN.md` (vision), `docs/ARCHITECTURE.md` (technical
design), `docs/MVP_TIMELINE.md` (the 4-week plan), and `docs/DEV_SETUP.md`
(macOS setup). The repo-root `README.md` is the human-facing overview; keep it in
sync when features, controls, setup steps or the repo layout change.

## Division of labor (most important section)

**The coding agent (Claude) owns all _text_:**
- GDScript files (`.gd`)
- Godot resource files (`.tres`) and other text-editable project config
- Documentation (`docs/`, `CLAUDE.md`)
- `project.godot` settings that are safe to edit as text

**The human owns Godot editor and Aseprite work by default:**
- Wiring nodes together into scenes (`.tscn`)
- Building level geometry (CSG blockouts, etc.)
- Visual tuning (lighting, materials, camera placement)
- Drawing pixel art in Aseprite and importing it (Aseprite Wizard, import settings)

**The agent may operate the Godot editor when the human explicitly delegates a
specific editor task.** An instruction such as “build this room in Godot” authorizes
the agent to create, edit, save, and playtest the scenes needed for that task.
Delegation applies only to the requested work.

For delegated work, prefer Godot's editor scripting APIs for node placement,
scene wiring, and saving. Use editor or game viewport captures for visual review.
Use OS mouse and keyboard automation when the task calls for direct UI interaction.
Use a separate project copy when the human is actively editing. Review the saved
scene diff, playtest the requested behavior, and report what was verified.

**The agent may use Aseprite when the human explicitly delegates a specific art
task.** An instruction such as “draft an Ice Cone icon in Aseprite” authorizes
creating or editing the requested asset, saving its editable `.aseprite` source,
and exporting a preview. When the request includes Godot integration, import or
wire up the asset and verify it in play mode as part of the same task.

For delegated art work, prefer Aseprite's batch CLI and Lua API. Follow the
project's DawnBringer 32 palette, asset dimensions, and import settings
([ADR-0027](docs/adr/0027-aseprite-as-art-source-and-importer.md),
[ADR-0028](docs/adr/0028-pixel-art-content-standards.md)). Inspect the export at
its intended display size and share a preview. For temporary replacements,
preserve the original asset and report how to restore it.

When Godot editor or Aseprite work has not been delegated, give the human **clear, numbered,
step-by-step instructions** to follow, e.g.:

> 1. In the Scene panel, right-click `Player` → *Add Child Node* → `Camera3D`.
> 2. Select the new `Camera3D` and set its *Transform → Position → Y* to `1.6`.
> 3. Save the scene (`Cmd+S`).

Keep instructions concrete, with exact menu paths, tool or node types, settings,
and values as applicable.

### Delegated animated world props

- Read the game design and relevant art standards. Inspect nearby assets and any
  reference the human supplied. For a new design, show one pose at its intended
  game scale before spending time on the full animation.
- Check where the prop attaches and how the player reaches it. For a wall mount,
  align the sprite to the wall and inspect it from an angled approach. Check that
  the interaction area is reachable from the playable side.
- Before wiring animations, agree on what triggers each one, what changes in
  gameplay, and how repeat input behaves during playback. A tagged return
  animation needs a gameplay trigger if players are expected to see it.
- Use the latest saved Aseprite file as the source when the human edits the art.
  Check which frames and layers changed, carry those edits through the animation
  where needed, and keep the editable source available for regeneration.
- Reopen the saved Godot resource in a fresh process and check that every
  animation frame has visible texture pixels. Frame counts and timing can pass
  even when the saved atlas is empty. Run the interaction in the affected
  scenes, capture and inspect an in-game view for placement and readability,
  and report which checks passed or remain unverified.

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
- **Use the `Log` autoload instead of `print()`** for any diagnostic output, with a level
  and a category tag (ADR-0026): `Log.debug/info/warn/error("Category", "message")`.
  `Log.write("message")` is a legacy alias (INFO, no category). The `Log` autoload
  mirrors messages to `boomer-shooter-game/logs/game.log` (gitignored, debug-only,
  truncated each run) and traces every `EventBus` signal, so the agent can read it
  directly without copy-paste.

## Testing (TDD)

Use TDD as a core methodology whenever feasible.

- Single-responsibility scripts should have **all of their public methods tested**.
- **Avoid fragile tests** for things that change a lot (e.g. menu UI layout).
- Framework: **GUT** (Godot Unit Test), run from the command line. See `docs/DEV_SETUP.md`
  for install and run instructions. From `boomer-shooter-game/`:
  `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit`

## How we work

1. **Propose** — the agent explains *what* it plans to change and *why* before editing,
   especially for anything outside the immediate scope of the request.
2. **Review** — the human reviews and acknowledges.
3. **Implement** — the agent makes the text changes and performs explicitly
   delegated Godot editor or Aseprite work. The human gets numbered instructions
   for the work they will do themselves.
4. **Commit only on explicit approval** — the agent must not `git commit` any changes
   without the human explicitly asking. Code edits can be made and tested first;
   committing is a separate, human-triggered step.

**Scope discipline (post-MVP):** the 4-week MVP is complete; `docs/MVP_TIMELINE.md` is
now the historical record. The current phase is the **art pass** — replacing placeholders
with authored pixel art under ADR-0027/ADR-0028.
- **New mechanics only through an approved plan** in `docs/plans/`. An art, polish or
  bug-fix task never grows a new mechanic on the side; flag it and propose a plan instead.
- **Keep the game shippable after every change:** tests green and the full title → play →
  win/lose → restart loop still working.
- **One feature or asset per plan,** small enough to finish and verify in one pass.

### Presenting docs & editor tutorials (Claude artifacts)

We present output as **Claude artifacts** — private claude.ai pages published with the
`Artifact` tool, with feedback through comment threads (`ArtifactComments`). See
`docs/tooling/claude-artifacts.md` and
[ADR-0029](docs/adr/0029-claude-artifacts-for-presented-docs-and-tutorials.md), which
supersedes the earlier lavish-axi workflow (ADR-0008):

- **Docs for your review/decision** (plans, design specs, ADRs, comparisons, reports):
  markdown stays canonical and committed; the agent renders an HTML page into the
  gitignored `.artifacts/`, publishes it as a private artifact, shares the link, reads the
  comment threads sent to Claude, and folds feedback back into the markdown (republishing
  to the same URL). Trivial replies stay in the terminal; fall back to markdown when the
  `Artifact` tool isn't available.
- **ADR drafts and plans MUST always be presented as an artifact before implementation
  begins.** After writing the markdown, immediately render and publish it, give the link,
  and wait for feedback. Do not proceed to code until the human has approved.
- **Godot-editor instructions** are authored as **committed self-contained HTML tutorials**
  in `docs/tutorials/`, using the shared `_theme.css` (no CDN). Publish them by converting
  with `python3 docs/tooling/artifact_page.py docs/tutorials/<name>.html` and publishing
  the result from `.artifacts/`.
- Never put secrets or credentials in an artifact, and never change who can see one —
  sharing is the human's call.
