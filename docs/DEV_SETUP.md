# Development Environment Setup (macOS)

Everything needed to build, run, test, and export the project on macOS. The MVP targets
**macOS only**; cross-platform export comes later.

> Steps the **agent** can do are shell commands or text edits. Steps that require the
> **Godot editor** are written as numbered instructions for you to follow (per the
> division of labor in `CLAUDE.md`).

## 1. Prerequisites

- **macOS 11 (Big Sur) or newer** — required by the Godot Homebrew cask.
- **Homebrew** — the package manager we use to install Godot. If you don't have it:

  ```sh
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  ```

## 2. Install the Godot 4 engine

Install the **standard** build (GDScript). Do **not** install `godot-mono` — that's the
C#/.NET build, and this project uses GDScript only.

```sh
brew install --cask godot
```

- Current stable line is **Godot 4.6.x**.
- Alternative: download the macOS app directly from
  <https://godotengine.org/download/macos> and drag it to `/Applications`.
- On first launch, macOS Gatekeeper may block it. If so: *System Settings → Privacy &
  Security → "Open Anyway"*, or right-click the app → *Open*.

Verify from the command line:

```sh
godot --version
```

(If `godot` isn't on your `PATH`, the binary inside the app bundle is at
`/Applications/Godot.app/Contents/MacOS/Godot` — you can symlink it or add an alias.)

## 3. Install Xcode Command Line Tools

Provides `git`, plus `codesign` and `ditto`, which Godot needs to produce a macOS
export.

```sh
xcode-select --install
```

Full **Xcode** (from the App Store) is only needed later for **notarization** (Week 4 /
distribution), not for local dev builds.

## 4. Version control (Git)

Git ships with the Command Line Tools above. When we initialize the repo we'll add a
Godot-appropriate `.gitignore` covering at least:

```
.godot/
.import/
/export/        # build output
*.tmp
```

> Not done in this documentation phase — listed here so it's ready when coding starts.

## 5. Install export templates (editor step)

> **Export templates:** prebuilt engine binaries Godot embeds into your exported game,
> one set per Godot version. Required before *any* export, including a local macOS build.

1. Open the project in Godot.
2. Menu bar: **Editor → Manage Export Templates…**
3. Click **Download and Install** and wait for it to finish.
4. Re-run this whenever you upgrade Godot to a new version.

## 6. macOS export — two tiers

### Tier A — Local / dev build (Week 1 milestone)

Goal of Week 1's "*a Mac build runs*" done-when. This uses **ad-hoc signing**, which
requires **no Apple Developer account**.

1. Menu bar: **Project → Export…**
2. Click **Add… → macOS** to create a preset.
3. In **Code Signing**, leave it on the default ad-hoc / built-in signing (no
   certificate needed).
4. Click **Export Project…**, choose an output path (e.g. `export/`), and export.
5. Run the resulting `.app` to confirm it launches.

> Ad-hoc signed builds run on *your* machine. They are not distributable to other
> machines without warnings — that's what Tier B solves.

### Tier B — Distribution / notarization (deferred to Week 4)

Needed only when packaging for other people. Requires:

- An **Apple Developer Program** membership and a **Developer ID Application**
  certificate.
- An **App Store Connect API key** (Issuer ID, Key ID, and the `.p8` key file).
- Godot configured with **Xcode codesign** + **Xcode notarytool** in the export preset,
  or manual signing/notarization:

  ```sh
  codesign --deep --force --options runtime \
    --sign "Developer ID Application: Your Name (TEAMID)" path/to/Game.app
  ditto -c -k --sequesterRsrc path/to/Game.app Game.zip
  xcrun notarytool submit Game.zip \
    --apple-id "you@example.com" --team-id "TEAMID" \
    --password "app-specific-password" --wait
  ```

Documented now so packaging isn't a late surprise; we'll fill in real values in Week 4.

## 7. Running the project & tests from the CLI

Run the game headless or windowed from the project directory:

```sh
godot --path .                 # open/run the project
godot --headless --path . ...  # no window (useful for automation)
```

### Testing framework — GUT

We use **GUT (Godot Unit Test)** for the TDD workflow (`CLAUDE.md` → Testing). It runs
both inside the editor and from the command line, which is what we use for fast TDD
loops and any future CI.

**Install** (either method):
- *Editor:* **AssetLib** tab → search **"GUT"** → Download → Install into `addons/gut/`.
- *Git:* clone the GUT repo into `addons/gut/`.

Then enable it: **Project → Project Settings → Plugins → GUT → Enable** (editor step).

**Run tests from the CLI** (exact flags depend on the GUT version; confirmed when we set
it up):

```sh
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit
```

Test scripts live in `/test` and target the public methods of single-responsibility
scripts (e.g. `health.gd`). Avoid fragile tests for volatile UI.

### Combat telemetry & bot playtests

Debug tooling for measuring enemy behaviour and difficulty
([ADR-0030](adr/0030-combat-telemetry-and-bot-playtests.md)). Both need a debug build
(running from the editor or the CLI) and do nothing in normal play.

**Record a playthrough you play yourself:**

```sh
godot --path . -- --telemetry
```

Each level run becomes one file in `logs/telemetry/`. Analyse it from the repo root:

```sh
python3 tools/analyze_telemetry.py boomer-shooter-game/logs/telemetry
```

**Let the bot play.** One match:

```sh
godot --headless --fixed-fps 60 res://scenes/debug/bot_match.tscn -- --bot \
  --scene=res://scenes/levels/torch_keep.tscn --route=res://scenes/levels/torch_keep_bot_route.tres \
  --profile=average --seed=1
```

A batch (every profile × level × seed, in parallel, then analysed), from the repo root:

```sh
tools/run_bot_matches.sh my-batch 20                    # all profiles, torch_keep + arena
tools/run_bot_matches.sh quick 10 average torch_keep    # one profile, one level
tools/run_bot_matches.sh old 10 average level_01        # the original MVP level (debug)
```

Bot skill lives in `resources/debug/bot_{novice,average,skilled}.tres`; each level the bot
plays needs a `BotRoute` resource (e.g. `scenes/levels/torch_keep_bot_route.tres`); an
interact point waits for the nearest lever there to switch on. The
analyser's Python tests run with `python3 -m unittest tools/test_analyze_telemetry.py`.

> **Alternative considered — gdUnit4.** Richer tooling (mocking, scene testing,
> JUnit/HTML reports, an official GitHub Action). We chose **GUT** because it has a much
> larger corpus of public examples, which makes agent-written tests more reliable. If we
> later want gdUnit4's tooling, migrating is straightforward — both run from the CLI.

## 8. Optional: external code editor

The agent edits `.gd`/`.tres` files as text, and Godot's built-in script editor is fine.
If you prefer an external editor, **VS Code** with the **`godot-tools`** extension gives
GDScript syntax, the language server (LSP), and debugging. Point its Godot path setting
at your installed Godot binary.

## 9. Aseprite Wizard (animated sprite imports)

Per [ADR-0027](adr/0027-aseprite-as-art-source-and-importer.md), animated sprites are
authored in Aseprite and imported into `SpriteFrames`/`AnimatedSprite2D`/
`AnimatedSprite3D` via the **Godot Aseprite Wizard** editor addon — required the first
time any feature needs a real frame animation (see
[`plans/wall-torches.md`](plans/wall-torches.md)).

**Install** (editor step):
1. Open the project in Godot. Menu bar: **AssetLib** tab → search **"Aseprite Wizard"**.
2. Select the **v9.8.0-4** result (targets Godot 4.x) → **Download** → **Install**.
3. **Project → Project Settings → Plugins → Aseprite Wizard → Enable.**

**Aseprite CLI path** — this is an **editor-wide setting** (applies to every project on
this machine, not just this one), and on macOS it defaults to
`/Applications/Aseprite.app/Contents/MacOS/aseprite` automatically, so no action is
needed if Aseprite is installed there. If it isn't found: menu bar →
**Project → Tools → Aseprite Wizard → Config…** and set the command path there.

**Main import tool**: menu bar → **Project → Tools → Aseprite Wizard → Spritesheet
Wizard Dock…** — a panel docked at the bottom of the editor. There is no right-click
context-menu entry for this; it's only reachable through that menu.

**Layer scoping**: to import one layer's tagged animation while excluding a static
sibling layer on the same canvas, use the dock's **"Exclude layers with name matching
pattern:"** field (set it to the layer name to drop, e.g. `body`) — it's a regex matched
via substring search against each layer name (confirmed by reading
`addons/AsepriteWizard/aseprite/aseprite.gd`'s `_get_exception_layers`, which passes
matches to Aseprite as `--ignore-layer`), so a plain name needs no escaping. The nearby
**Only include visible layers** checkbox does something different — it only reacts to a
layer's eye-icon toggle, not its name.

**Verify this works before drawing any real art** — see the spike test in
[`tutorials/wall-torches.html`](tutorials/wall-torches.html) Part 0. This addon is
**development-only**: removing it later leaves already-imported `SpriteFrames` working
(ADR-0027).
