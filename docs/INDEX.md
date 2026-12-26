# Documentation Index

**Read this before any non-trivial change.** It is the single source of truth for
what to read first and for every architectural decision on record.

## Core docs to read first

| Doc | What it covers |
|-----|----------------|
| [../README.md](../README.md) | Project overview, quick start, controls, repo map. |
| [GAME_DESIGN.md](GAME_DESIGN.md) | The vision — what we're building and why. |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Detailed technical design and target folder layout. |
| [MVP_TIMELINE.md](MVP_TIMELINE.md) | The 4-week MVP plan and scope discipline. |
| [DEV_SETUP.md](DEV_SETUP.md) | macOS setup, running the project, and testing with GUT. |

## Architecture Decision Records

Append-only history of significant architectural decisions. See
[adr/README.md](adr/README.md) for how/when to write one. **This table is updated
on every ADR create or status change.**

| # | Title | Status | Date |
|---|-------|--------|------|
| [0001](adr/0001-projectile-magic-combat-not-hitscan.md) | Projectile- and magic-based combat, not hitscan | Accepted | 2026-06-04 |
| [0002](adr/0002-signals-and-event-bus-for-decoupling.md) | Decouple systems via signals and an `event_bus` autoload | Accepted | 2026-06-04 |
| [0003](adr/0003-retro-rendering-via-project-settings.md) | Retro look via project settings, not per-object shaders | Accepted | 2026-06-04 |
| [0004](adr/0004-data-driven-content-via-resources.md) | Data-driven content via typed `Resource` files | Accepted | 2026-06-04 |
| [0005](adr/0005-godot-4x-and-statically-typed-gdscript.md) | Godot 4.x with statically-typed GDScript | Accepted | 2026-06-04 |
| [0006](adr/0006-macos-only-mvp-target.md) | Target macOS only for the MVP | Superseded by ADR-0032 | 2026-06-04 |
| [0007](adr/0007-gut-for-testing.md) | Use GUT for testing, run from the command line | Accepted | 2026-06-04 |
| [0008](adr/0008-lavish-axi-for-presented-docs-and-tutorials.md) | Use lavish-axi for presented docs and editor tutorials | Superseded by ADR-0029 | 2026-06-04 |
| [0009](adr/0009-window-scaling-and-fullscreen-debug-windowed.md) | Window scaling + fullscreen-release / windowed-debug | Accepted | 2026-06-06 |
| [0010](adr/0010-collision-layers-friendly-fire.md) | Collision layers for friendly-fire prevention | Accepted | 2026-06-06 |
| [0011](adr/0011-player-hp-authority-game-state-and-health-component.md) | Player HP authority — game_state and health component | Accepted | 2026-06-06 |
| [0012](adr/0012-spell-caster-component-pattern.md) | Spell-caster component pattern — spell-switching is an independent add-on | Accepted | 2026-06-06 |
| [0013](adr/0013-player-mana-model-game-state-no-mana-component.md) | Player mana model — game_state fields, no Mana component | Superseded by ADR-0023 | 2026-06-06 |
| [0014](adr/0014-objective-interaction-and-win-lose-loop.md) | Objective + interaction + win/lose loop | Accepted | 2026-06-06 |
| [0015](adr/0015-win-lose-presentation-scene-flow-and-restart.md) | Win/lose presentation, scene flow & restart loop | Accepted | 2026-06-12 |
| [0016](adr/0016-audio-manager-autoload-and-sound-stubs.md) | AudioManager autoload + sound-stub architecture | Accepted | 2026-06-12 |
| [0017](adr/0017-retro-environment-and-fog-resource.md) | Retro environment & fog via committed `Environment` resource | Accepted | 2026-06-12 |
| [0018](adr/0018-centralized-health-lookup.md) | Centralized Health lookup for damage resolution | Accepted | 2026-06-14 |
| [0019](adr/0019-editor-wired-node-references.md) | Prefer editor-assigned `@export` node references over name lookups | Accepted | 2026-06-14 |
| [0020](adr/0020-projectile-spawn-factory.md) | Shared projectile spawn factory | Accepted | 2026-06-14 |
| [0021](adr/0021-state-machine-component-for-enemy-ai.md) | Reusable state-machine component for enemy AI | Accepted | 2026-06-14 |
| [0022](adr/0022-weapon-viewmodel-procedural-2d-overlay.md) | Weapon viewmodel as a procedural 2D screen-space overlay | Accepted | 2026-06-17 |
| [0023](adr/0023-wand-bag-of-holding-weapon-model.md) | Wand & bag-of-holding weapon model (supersedes ADR-0013) | Superseded by ADR-0034 | 2026-06-18 |
| [0024](adr/0024-faction-based-enemy-behaviour.md) | Faction-based enemy behaviour | Accepted | 2026-06-21 |
| [0025](adr/0025-fall-damage-model.md) | Fall damage model | Accepted | 2026-06-26 |
| [0026](adr/0026-leveled-tagged-logging-and-event-bus-tracing.md) | Leveled & tagged logging with EventBus tracing | Accepted | 2026-06-26 |
| [0027](adr/0027-aseprite-as-art-source-and-importer.md) | Aseprite as the art source format, imported via Aseprite Wizard | Accepted | 2026-08-07 |
| [0028](adr/0028-pixel-art-content-standards.md) | Pixel-art content standards — palette, resolution budget, import settings | Accepted | 2026-08-07 |
| [0029](adr/0029-claude-artifacts-for-presented-docs-and-tutorials.md) | Use Claude artifacts for presented docs and editor tutorials (supersedes ADR-0008) | Accepted | 2026-12-02 |
| [0030](adr/0030-combat-telemetry-and-bot-playtests.md) | Combat telemetry and bot playtests for measuring difficulty | Accepted | 2026-12-03 |
| [0031](adr/0031-spell-driven-enemy-death-animations.md) | Spell-driven enemy death animations | Accepted | 2026-12-08 |
| [0032](adr/0032-alpha-release-builds-headless-export-and-github-releases.md) | Alpha release builds — headless export, build script, GitHub Releases (supersedes ADR-0006) | Accepted | 2026-12-08 |
| [0033](adr/0033-levels-blocked-out-by-committed-builder-scripts.md) | Levels blocked out by committed builder scripts | Proposed | 2026-12-25 |
| [0034](adr/0034-spellbook-with-per-spell-levels.md) | Spellbook with per-spell levels, replacing wands and the bag (supersedes ADR-0023) | Accepted | 2026-12-25 |
| [0035](adr/0035-pressure-plate-traps-and-trap-data.md) | Pressure-plate traps — linked components, `TrapData`, and positional sound | Accepted | 2026-12-25 |
| [0036](adr/0036-damage-kinds-and-player-screen-effects.md) | Damage kinds on `Health`, and one owner for the player's screen effects | Accepted | 2026-12-25 |

## Plans

Project plans live in [`plans/`](plans/). See the relevant plan before starting
the work it describes.

| Plan | Status |
|------|--------|
| [ADR System and Documentation Index](plans/adr-system-and-docs-index.md) | Implemented |
| [Door Texture — First Authored 3D-Surface Art](plans/door-texture.md) | Implemented |
| [Hinged Door Swing + Solid Doors](plans/hinged-door-swing.md) | Implemented |
| [Health potions](plans/health-potions.md) | Implemented |
| [Small potion drops](plans/small-potion-drops.md) | Implemented |
| [Level 1 — The Undercroft (2D map draft)](plans/level-1-dungeon-entrance-map.md) | Implemented |
| [Level 1 — The Undercroft: Build](plans/level-1-undercroft-build.md) | Implemented |
| [Wall Texture — First Tileable 3D-Surface Art](plans/wall-texture.md) | Implemented |
| [Wall Texture v2 — Cobblestone, Moss & Weathering](plans/wall-texture-v2-moss-and-cracks.md) | Implemented |
| [Floor & Ceiling Texture — Worn Stone Flagstones](plans/floor-ceiling-texture.md) | Implemented |
| [Dropped-Wand Pickup Art](plans/dropped-wand-pickup-art.md) | Implemented |
| [Fall Damage — Player & Enemies](plans/fall-damage.md) | Implemented |
| [First Pixel Art Asset — Spell Icons Tutorial](plans/first-spell-icons-tutorial.md) | Implemented |
| [Leveled Logging + EventBus Tracing](plans/leveled-logging-and-event-tracing.md) | Implemented |
| [Faction-Based Enemy Behaviour](plans/faction-based-enemy-behaviour.md) | Implemented |
| [Spell-Indicator Crosshair + Smarter Enemy AI](plans/crosshair-and-smarter-enemy-ai.md) | Implemented |
| [Lavish-AXI Adoption for Presented Docs & Editor Tutorials](plans/lavish-axi-adoption.md) | Implemented |
| [Orc Chaser Sprite — First Authored Enemy Art](plans/orc-chaser-sprite.md) | Implemented |
| [Projectile Color + Billboard Sprite](plans/projectile-color-and-billboard.md) | Accepted |
| [Refactor — Decouple Fragile Bindings & Remove Duplication](plans/refactor-decouple-and-dedupe.md) | Accepted |
| [Wand Viewmodel + Numeric HUD](plans/wand-viewmodel-and-numeric-hud.md) | Accepted |
| [Wand Viewmodel — Procedural Shaft → Drawn Sprite](plans/wand-viewmodel-sprite.md) | Implemented |
| [Week 2 — Combat Core](plans/week-2-combat-core.md) | Implemented |
| [Week 3 — Level + Systems](plans/week-3-level-and-systems.md) | Implemented |
| [Week 4 — Close the Loop + Polish](plans/week-4-close-the-loop-and-polish.md) | Implemented |
| [Window Scaling and Display Mode](plans/window-scaling-and-display-mode.md) | Implemented |
| [Wall Torches — First Animated Sprite](plans/wall-torches.md) | Implemented |
| [Toggleable Gargoyle Switches](plans/toggle-gargoyle-switches.md) | Implemented |
| [Combat Telemetry, Bot Playtests & Enemy Combat AI](plans/enemy-combat-ai-and-telemetry.md) | Implemented |
| [Ice Cone Death and Contact Shatter](plans/ice-cone-shatter-death.md) | Implemented |
| [Ice Cone Hit-Test Fix](plans/ice-cone-hit-test-fix.md) | Implemented |
| [Alpha Release Builds — macOS + Linux via Script and CI](plans/alpha-release-builds.md) | Implemented |
| [Spellbook and Spell Levels](plans/spellbook-and-spell-levels.md) | Implemented |
| [Pressure-Plate Traps — Swinging Blade and Floor Spikes](plans/floor-plate-traps.md) | Implemented |
| [Pressure-Plate Traps: Implementation Steps](plans/floor-plate-traps-implementation.md) | Implemented |
| [Screen Effects for All Player Damage](plans/player-damage-screen-effects.md) | Implemented |
| [Traps in the Undercroft](plans/undercroft-traps.md) | Implemented |

## Tooling

| Doc | What it covers |
|-----|----------------|
| [tooling/claude-artifacts.md](tooling/claude-artifacts.md) | Presenting docs for review and publishing editor tutorials as Claude artifacts. |
| [tooling/lavish-axi.md](tooling/lavish-axi.md) | *Superseded by claude-artifacts.md* — the old `lavish-axi` workflow, kept for the record. |
| [tooling/pixel-art-tooling.md](tooling/pixel-art-tooling.md) | Pixel-art & texture tools compared, palette guidance, Godot import gotchas, glossary. |

## Tutorials

Self-contained Godot-editor tutorials (committed HTML) live in
[`tutorials/`](tutorials/). See `docs/tooling/claude-artifacts.md` for how they're authored
and published.
