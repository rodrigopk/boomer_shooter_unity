# Boomer Shooter

A retro first-person **"boomer shooter"** built in **Godot 4**, inspired by **Hexen**
(magic and projectile combat, switch-gated progression) and **The Elder Scrolls: Arena**
(first-person dungeon crawling). Combat is projectile- and spell-based, not hitscan: a
firebolt flies through the air, and enemies can step out of its way.

The look is deliberately low-fidelity. The game renders at **640×360** and scales up with
nearest-neighbour filtering, enemies are flat billboard sprites that always face the
camera, and all art is hand-drawn pixel art on a single 32-colour palette.

> **"Boomer shooter"** is the modern name for FPS games in the style of the 1990s (Doom,
> Heretic, Hexen, Quake): fast movement, no reloading or aim-down-sights, sprite enemies,
> and key/switch progression through a level.

## Status

The 4-week MVP is complete: a level that can be played from the title screen to a win or
a loss. The game is now in **alpha**, with macOS and Linux builds published as
[GitHub pre-releases](https://github.com/rodrigopk/boomer_shooter_unity/releases). The playable level is now **The Undercroft**, the dungeon
entrance under a wizard's tower. You start at the foot of the tower's spiral stair (its top
door is locked) and fight through a gatehouse, a pillared hall, a library, a flooded cistern,
an ossuary crypt and a warden's court to a spiral stair down to the next level. The earlier
levels, **Torch Keep** and the MVP mini-level `level_01`, are kept as debug levels. Work since then has been an **art pass**,
replacing placeholder art with drawn pixel art (wall, floor, ceiling and door textures,
spell icons, the wand viewmodel, animated wall torches,
gargoyle chain switches, and the orc Melee Chaser).

| Area | State |
|------|-------|
| Version | `0.4.0-alpha` (from `application/config/version` in `project.godot`) |
| Target platforms | macOS (universal) and Linux x86_64 ([ADR-0032](docs/adr/0032-alpha-release-builds-headless-export-and-github-releases.md)) |
| Engine | Godot 4.6 (GL Compatibility renderer), statically-typed GDScript |
| Tests | 380 GUT tests across 41 test scripts |
| Art | Pixel art in Aseprite, DawnBringer 32 palette; placeholders where no art exists yet |
| Audio | Spell casts, Firebolt hits and enemy fire deaths, frozen enemy shatters, Melee Chaser swings and impacts on enemies, player damage and death, doors opening, chains, and potions |

## Features

**Core loop:** move → cast spells → fight enemies → pull the levers (in the Undercroft, the
Library lever opens the Cistern Gate; the Bone Chapel lever opens the Seal Gate and the
crypt shortcut and arms the exit) → walk down the Descent Stair to the exit chamber to win. On death, the view turns 180° and falls to the ground under a red tint before the Game Over prompt appears. Either way you can restart.

**Health potions** — Walk over a red vial while injured to recover 25% (small) or 50% (medium) of maximum HP. Each vial is single-use and stays in place at full health.
Each orc and Goblin Archer has an independent 25% chance to drop one small vial on death.
Ranged Casters never drop potions. Uncollected drops disappear on restart.

- **A spellbook that grows with use.** You always carry all three spells, switch with the
  number keys and cast without limits. Each spell has its own level, from 1 to 5, and
  becomes more accurate as it rises. You gain experience by dealing damage with a spell,
  and twice as much for the killing hit. Levels reset each run.
- **Three spells,** all defined as data:
  - **Firebolt** — fast, cheap projectile that bursts into a small fireball on impact.
  - **Lightning** — rapid-fire projectile with a brief burst of blue arcs on impact.
  - **Ice Cone** — a held spray of frost streaks, snowflakes, and ice crystals from the wand tip that lasts while you hold the button. At low levels it sways from side to side. Each tick damages enemies whose bodies overlap the spray and scatters snowflakes and ice crystals on impact.
- **Firebolt and Lightning kills** leave a pile of ash after the enemy burns or is electrocuted.
- **Ice Cone kills** leave a frozen statue that shatters when the player or another enemy touches it.
- **Three enemy types** use eight-frame walk cycles that follow movement speed. Attack animations take priority.
  - **Melee Chaser** — a horned, axe-wielding orc. Closes in, circles you, then winds up (it tints yellow) and lunges
    in a straight line with a downward axe chop. Side-step or back off during the wind-up to dodge. Only one chaser lunges at you at
    a time.
  - **Ranged Caster** — keeps its distance, side-steps while it fires, leads moving
    targets, and only runs for cover when badly hurt or under heavy fire.
  - **Goblin Archer** — a smaller, faster goblinoid with 30 HP. Watch for the bow draw
    and sidestep the arrow to avoid 8 damage. In the Undercroft, one guards the Great Hall
    and another guards Warden’s Court. Run `scenes/levels/debug/debug_combat_arena_run.tscn`
    with F6 to face one directly ahead.
- **Faction-based AI.** Enemies belong to factions (goblinoid, cultist) that can be
  hostile, neutral or friendly to each other. They idle, patrol and socialize until they
  spot a hostile target, help friendly allies who are attacked, and give up the chase
  when they lose track of you. Enemy AI runs on a reusable state machine.
- **Traps.** A swinging blade (45 damage per hit) and floor spikes (35), both fired by a
  floor pressure plate. The player and enemies can set them off, and both get hurt. Traps
  run for about 30 seconds and rearm 90 seconds later; the plate stays sunk until then.
  Step around a plate or jump over it to avoid the trap. Blades stay hidden behind narrow
  slits in the ceiling and wall until they fire. Trap hits leave bloody boot
  prints behind a wounded enemy, and a splash when a trap kills one. The Undercroft has one of each: spikes at the foot of the
  Library steps, which you can lure enemies onto, and a blade at the entry to the Ossuary
  Crypt. Run `scenes/levels/debug/debug_traps_run.tscn` with F6 to try every kind.
- **Screen-edge damage effects** that show what hurt you and how badly: blood for melee, arrows
  and traps, electric arcs for Lightning, dust and cracks for falls.
- **Fall damage** for the player and enemies, scaled to max health.
- **HUD** with health, a wizard portrait that winces on damage, smiles on healing, and shows worsening injuries at 80%, 60%, 40%, and 20% health, the active spell's name and level, a bar showing progress to its next level,
  and a crosshair that shows the current spell.
- **Title and pause menus** with a Controls screen, plus game-over and victory overlays.
- **Retro rendering** from project settings: low internal resolution, viewport stretch,
  nearest-neighbour textures, fog, and a committed retro `Environment` resource.

## Controls

| Action | Input |
|--------|-------|
| Move | `W` `A` `S` `D` |
| Look | Mouse |
| Jump | `Space` |
| Cast spell (hold for Ice Cone) | Left mouse button |
| Switch to Firebolt / Ice Cone / Lightning | `1` / `2` / `3` |
| Interact (switches) | `E` |
| Pause / resume or go back from Controls | `Esc` |
| Navigate menus | Mouse or ↑ / ↓ |
| Select / confirm | Left click, `Enter` or `Space` |

Press **E** near a gargoyle switch to swing its door open. Once the chain stops moving,
press **E** again to close it. A prompt below the crosshair shows when you're close
enough to pull a lever.

Debug builds run in a window; release builds run fullscreen.

## Playing an alpha build

Download the latest build for your platform from
[Releases](https://github.com/rodrigopk/boomer_shooter_unity/releases):

- **macOS:** unzip and open `BoomerShooterGame.app`. Alpha builds aren't notarized by
  Apple, so macOS blocks the first launch. Allow it in **System Settings → Privacy &
  Security → Open Anyway**, or run
  `xattr -dr com.apple.quarantine BoomerShooterGame.app`.
- **Linux:** extract the `.tar.gz` and run `./BoomerShooterGame.x86_64` (needs OpenGL 3.3).

## Getting started

Full setup, including export templates and signing, is in
[`docs/DEV_SETUP.md`](docs/DEV_SETUP.md). The short version on macOS:

```sh
brew install --cask godot        # standard build, not godot-mono
xcode-select --install           # git, codesign, ditto
git clone <this repo>
cd boomer_shooter_unity/boomer-shooter-game
godot --path .                   # run the game
godot -e --path .                # open it in the editor
```

The Godot project lives in `boomer-shooter-game/`, not at the repo root. The GUT and
Aseprite Wizard addons are committed under `addons/`, so nothing else needs installing to
run the game or the tests. You only need [Aseprite](https://www.aseprite.org/) if you
are drawing or re-importing art.

### Running the tests

The project uses [GUT](https://github.com/bitwes/Gut) (Godot Unit Test) and test-driven
development. From `boomer-shooter-game/`:

```sh
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit
```

Tests live in `boomer-shooter-game/test/` and cover the public methods of each
single-responsibility script (health, factions, fall damage, spell levels, enemy AI states,
logger, and so on).

### Logs

In debug builds, the `Log` autoload writes leveled, category-tagged lines to
`boomer-shooter-game/logs/game.log` (gitignored, cleared each run) and traces every
`EventBus` signal. It's the first place to look when something misbehaves.

### Combat telemetry & bot playtests

To see what enemies actually do in a fight, launch with `--telemetry`:

```sh
cd boomer-shooter-game && godot --path . -- --telemetry
```

Each run writes a JSON-Lines file to `boomer-shooter-game/logs/telemetry/` (gitignored)
with 10 Hz positions, AI states, attacks and damage. Summarise runs with
`python3 tools/analyze_telemetry.py [dir]`.

A scripted bot can also play the levels headless, far faster than real time, at three
skill levels (novice, average, skilled), to measure difficulty:

```sh
tools/run_bot_matches.sh <batch-name> [runs=20]
```

See [ADR-0030](docs/adr/0030-combat-telemetry-and-bot-playtests.md) and
[`docs/DEV_SETUP.md`](docs/DEV_SETUP.md#combat-telemetry--bot-playtests).

### Building releases

One script builds both platforms. It checks the Godot version, imports, runs the tests,
exports, and packages the result into the gitignored `export/<version>/` folder:

```sh
tools/install_godot.sh        # once: export templates (+ Godot itself on Linux)
tools/build.sh                # or: tools/build.sh macos | linux
```

To publish a release, bump `application/config/version` in `project.godot`, commit, then
push a matching tag (`git tag v0.1.0-alpha && git push origin v0.1.0-alpha`). CI
(`.github/workflows/release.yml`) runs the same script and creates a GitHub
pre-release. Details, including manual editor exports and notarization, are in
[`docs/DEV_SETUP.md`](docs/DEV_SETUP.md#6b-release-builds--script-and-ci).

## Repository layout

```
.
├── README.md                  ← you are here
├── CLAUDE.md                  operating guidelines for the AI coding agent
├── .github/workflows/         CI: release builds on version tags
├── docs/
│   ├── INDEX.md               start here: doc index + every ADR and plan
│   ├── GAME_DESIGN.md         the vision
│   ├── ARCHITECTURE.md        technical design
│   ├── MVP_TIMELINE.md        the 4-week MVP plan
│   ├── DEV_SETUP.md           setup, running, testing, exporting, release builds
│   ├── adr/                   Architecture Decision Records (append-only)
│   ├── plans/                 implementation plans, one per feature
│   ├── release/               release-notes template for GitHub releases
│   ├── tooling/               how we use Claude artifacts, pixel-art tools
│   └── tutorials/             step-by-step Godot-editor and Aseprite tutorials (HTML)
├── tools/                     release build scripts, telemetry analysis, bot-playtest runner, art generators (tools/art/)
│                              (level builder scripts live in boomer-shooter-game/tools/levels/, ADR-0033)
└── boomer-shooter-game/       the Godot project
    ├── project.godot
    ├── addons/                GUT, Aseprite Wizard
    ├── assets/                palettes, textures, UI art (and .aseprite sources)
    ├── resources/             data: spells, enemies, environment (.tres)
    ├── scenes/                player, enemies, spells, items, props, UI, levels, debug
    ├── scripts/
    │   ├── autoload/          global singletons
    │   ├── components/        reusable behaviour (health, state machine, fall damage)
    │   ├── debug/             bot playtester (debug-only, ADR-0030)
    │   └── data/              typed Resource / data classes
    └── test/                  GUT unit tests
```

## Architecture in brief

The full design is in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), and every
significant choice has an ADR listed in [`docs/INDEX.md`](docs/INDEX.md). The main ideas:

- **Data-driven content.** Spells and enemies are Godot `Resource` files (`.tres`) backed
  by typed scripts (`SpellData`, `EnemyData`). A new spell or enemy is mostly a new
  resource, not new code.
- **Decoupled systems.** Systems talk through Godot signals and a global `EventBus`
  autoload rather than calling each other directly.
- **Reusable components.** Behaviour shared by the player and enemies, such as `Health`,
  `StateMachine` and `FallDamage`, lives in small component scripts.
- **Shared factories.** Player and enemy attacks spawn through the same
  `Projectile.spawn` / `ConeArea.spawn` paths, so both sides of a fight use one system.
- **Retro look from project settings,** not per-object shaders.

**Autoload singletons** (globally available nodes Godot creates at startup):

| Autoload | Owns |
|----------|------|
| `Log` | Leveled, tagged logging to the Output panel and `logs/game.log` |
| `DisplayManager` | Window scaling; fullscreen in release, windowed in debug |
| `EventBus` | Global signals for cross-system events |
| `GameState` | Player health and win/lose state |
| `AudioManager` | Spell cast, impact, melee swing, and player damage playback |
| `CombatTelemetry` | Debug-only combat recording, dormant unless launched with `--telemetry` / `--bot` |

## Art pipeline

All art is pixel art drawn in **Aseprite** and forced to the **DawnBringer 32** palette
(`boomer-shooter-game/assets/palettes/dawnbringer_32.gpl`). Content standards
([ADR-0028](docs/adr/0028-pixel-art-content-standards.md)) fix the resolution budget
(64×64 world tiles at 32 texels per metre, 128×128 enemy billboards, HUD and viewmodel at
native 640×360 scale) and the import settings (lossless, nearest filtering). Animated
sprites are imported with the **Aseprite Wizard** addon
([ADR-0027](docs/adr/0027-aseprite-as-art-source-and-importer.md)). Tool comparisons and
gotchas are in [`docs/tooling/pixel-art-tooling.md`](docs/tooling/pixel-art-tooling.md).

## How this project is built

This is a solo project developed with an AI coding agent (Claude Code), with a strict
split of responsibilities:

- **The agent owns text:** GDScript, `.tres` resources, safe `project.godot` settings,
  tests and documentation.
- **The human owns Godot editor and Aseprite work by default.**
  When explicitly delegated a specific editor task, the agent can create, edit,
  save, and playtest the scenes it needs. The preferred workflow uses Godot editor
  scripting for scene edits and viewport captures for visual review.
- **Delegated art work** uses Aseprite's batch CLI and Lua API to create or edit
  assets, save editable source, and export a preview. When the request includes
  Godot integration, the agent also wires up the export and verifies it in play mode.

When Godot editor or Aseprite work is left to the human, the agent writes a
step-by-step HTML tutorial in
[`docs/tutorials/`](docs/tutorials/) and publishes it as a private
[Claude artifact](docs/tooling/claude-artifacts.md) for the human to follow and comment
on. Plans and ADR drafts are reviewed the same way before any code is written.

The working agreement, including coding conventions, TDD expectations, when an ADR is
required, and the commit policy, is in [`CLAUDE.md`](CLAUDE.md).

## Contributing conventions

- Statically-typed GDScript everywhere; `snake_case` for variables and functions,
  `PascalCase` for classes and nodes, `ALL_CAPS` for constants.
- One responsibility per script; prefer signals over direct cross-node calls.
- Write tests first where feasible; every public method of a single-responsibility script
  gets a test.
- Use `Log.info("Category", "message")` (or `debug` / `warn` / `error`) instead of `print()`.
- Architectural changes (new autoloads, communication patterns, data schemas, rendering
  approach, third-party addons) need an ADR. See [`docs/adr/README.md`](docs/adr/README.md).
- Follow [Conventional Commits](https://www.conventionalcommits.org/) style
  (`feat(art): …`, `fix(ui): …`, `docs(adr): …`).
