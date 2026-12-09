# Plan: Alpha Release Builds — macOS + Linux via Script and CI

- **Status:** Implemented
- **Type:** Tooling / release engineering (no gameplay change)
- **Related ADRs:** [ADR-0032](../adr/0032-alpha-release-builds-headless-export-and-github-releases.md)
  (this decision; supersedes [ADR-0006](../adr/0006-macos-only-mvp-target.md)),
  [ADR-0007](../adr/0007-gut-for-testing.md) (tests gate the build),
  [ADR-0027](../adr/0027-aseprite-as-art-source-and-importer.md) (addon fix)

## Goal

Pushing a tag like `v0.1.0-alpha` produces a GitHub **pre-release** with a macOS zip, a
Linux tarball and checksums. The same build runs locally with `tools/build.sh`.

## What gets added

```
.github/workflows/release.yml     CI: build on tag → pre-release; manual run → artifacts only
tools/godot-version.txt           pinned engine version, e.g. 4.6.3
tools/install_godot.sh            download pinned Godot + export templates (CI, optional locally)
tools/build.sh                    version check → import → GUT → export → package
boomer-shooter-game/export_presets.cfg   + "Linux" preset; macOS preset gets version fields
boomer-shooter-game/project.godot        + application/config/version="0.1.0-alpha"
```

## Steps

### 0. Fix the clean-checkout addon break (prerequisite)

The root `.gitignore` rule `export/` also ignores `addons/AsepriteWizard/export/`, so
`export_plugin.gd` was never committed. On a fresh clone the plugin fails to load, with a
parse error during import. Tests still pass, but CI would build from a clone.

1. Change the root `.gitignore` rule to `/export/` (repo root only). The game folder's
   `.gitignore` already has `/export/`.
2. Restore `addons/AsepriteWizard/export/` from the upstream Aseprite Wizard **v9.8.0**
   release (the version in `plugin.cfg`), or from your Mac's copy if it has the folder.
   Compare the restored copy against upstream before committing.
3. Verify: a clean clone imports with no addon errors.

### 1. Version and presets

1. Add `application/config/version="0.1.0-alpha"` to `project.godot`.
2. Add a **Linux** preset to `export_presets.cfg`: x86_64, `embed_pck=true` (a single
   executable file), release template, no console wrapper.
3. macOS preset: keep it universal with built-in ad-hoc signing. Leave
   `application/short_version` / `version` empty in the committed preset. *(Changed
   during implementation: empty fields become `1.0.0`, not the project version, and
   Apple requires a numeric version. `build.sh` fills in the numeric part, `0.1.0`, for
   the export only and restores the preset afterwards.)*

### 2. `tools/godot-version.txt` + `tools/install_godot.sh`

- `godot-version.txt` holds `4.6.3`.
- `install_godot.sh [dest]` downloads `Godot_v<ver>-stable_linux.x86_64.zip` and
  `Godot_v<ver>-stable_export_templates.tpz` from `github.com/godotengine/godot/releases`,
  installs the templates into the OS's template folder
  (`~/.local/share/godot/export_templates/<ver>.stable` on Linux,
  `~/Library/Application Support/Godot/export_templates/<ver>.stable` on macOS) and prints
  the binary path. If the templates are already installed, it does nothing. It checks the
  downloads against Godot's published `SHA512-SUMS.txt`.

### 3. `tools/build.sh`

```
tools/build.sh [all|macos|linux]      # default: all
env: GODOT (default: godot), SKIP_TESTS=1 (local only; CI never sets it)
```

1. Check that `godot --version` matches `godot-version.txt` and that the templates are
   installed. Otherwise fail with a clear message that points to `install_godot.sh`.
2. Read the version from `project.godot`. If `GITHUB_REF_NAME` is a tag, require it to be
   `v<version>`.
3. `godot --headless --path boomer-shooter-game --import` (needed on clean checkouts).
4. Run GUT. Stop on any failure.
5. Export each preset with `--export-release` into a temp folder under `export/`.
6. Package into `export/<version>/`:
   - `boomer-shooter-<version>-macos.zip`: Godot writes the zip directly, which keeps the
     `.app` bundle's permissions intact.
   - `boomer-shooter-<version>-linux-x86_64.tar.gz`: a tarball keeps the executable bit.
     Includes a short `README.txt`.
   - `SHA256SUMS`.
7. Print the artifact paths and sizes.

### 4. `.github/workflows/release.yml`

- Triggers: `push` of tags `v*`, and `workflow_dispatch`.
- `ubuntu-latest`, `permissions: contents: write`.
- Steps: checkout → cache the templates and Godot binary (key = `godot-version.txt`
  contents) → `tools/install_godot.sh` → `tools/build.sh all` →
  - on tag: `gh release create "$GITHUB_REF_NAME" export/<ver>/* --prerelease --title ... --notes-file ...`.
    The notes come from a template with tester instructions (see step 5).
  - on manual run: `actions/upload-artifact` only. Nothing is published.
- Only GitHub-owned Actions are used.

### 5. Tester-facing docs

- `docs/release/RELEASE_NOTES_TEMPLATE.md`: what's in an alpha, how to run each build,
  the macOS Gatekeeper workaround (*System Settings → Privacy & Security → Open Anyway*,
  or `xattr -dr com.apple.quarantine BoomerShooterGame.app`), and the Linux
  `chmod +x` / OpenGL 3.3 requirement.
- `README.md`: a "Download an alpha build" section and a "Build a release locally"
  section. Update the repo map.
- `docs/DEV_SETUP.md`: new §7 "Release builds (script + CI)" and a note that Linux is now
  a target. Section 6 stays for manual editor exports.
- `docs/INDEX.md`: ADR-0032 row, ADR-0006 → *Superseded by ADR-0032*, and this plan's row.

## Verification

- **Clean clone** in a scratch folder: `install_godot.sh`, then `build.sh all`. It
  succeeds and produces 3 files in `export/0.1.0-alpha/`.
- **Linux smoke test** on this machine: extract the tarball, launch the game, and check
  that it reaches the title screen and loads a level. The log is read from the
  user-data dir. I'll also try a short headless run to confirm the pck loads.
- **macOS zip inspection:** `unzip -l` shows `BoomerShooterGame.app/Contents/MacOS/...`
  and `Info.plist` has the version. `codesign` can't run on Linux, so **you run the zip
  on your Mac**: download → allow → play title → level → win/lose → restart.
- **Failure paths:** a failing test, a tag/version mismatch and missing templates each
  stop the build with a clear message.
- **CI:** first a `workflow_dispatch` run (artifacts only, nothing public). Then **you**
  push the first real tag `v0.1.0-alpha`. I won't push tags or publish a release
  without your go-ahead.

## Out of scope

Notarization or a paid Apple account, Windows, itch.io/Steam, auto-updates, a
per-commit test CI workflow (a cheap follow-up: same script, `build.sh` minus
export), changelog automation.

## Open questions

1. Is **`0.1.0-alpha`** the right first version?
2. Does your Mac's copy of `addons/AsepriteWizard/` have the `export/` folder? If so,
   I'll restore from it. Otherwise from upstream v9.8.0.

## Results

Implemented on 2026-12-09.

- **Addon fix:** the `.gitignore` rule is now `/export/`. `addons/AsepriteWizard/export/`
  is restored from upstream v9.8.0-4; the rest of the addon was byte-identical to
  upstream. That folder is the addon's export plugin, which strips Aseprite Wizard's
  editor metadata (including host file paths) from exported scenes, so it matters for
  release builds. A clean tree now imports with no script errors.
- **Local build** (this Linux machine, Godot 4.6.3): `tools/build.sh all` takes about
  30 s once templates are installed. It produced a 62 MB macOS zip and a 28 MB Linux
  tarball. 317/317 tests pass.
- **Clean-tree build:** a copy of the working tree without `.godot/` built both
  platforms.
- **Linux smoke test:** the extracted build starts the main scene headless and on the
  real display (OpenGL 4.6 / Compatibility renderer on Mesa), with no errors.
- **macOS zip:** contains a signed `BoomerShooterGame.app` (`_CodeSignature/`,
  executable bit kept), and `Info.plist` reports `0.1.0`. The human confirmed the
  build runs on their Mac (2026-12-09).
- **Failure paths checked:** tag/version mismatch, missing templates, wrong or missing
  Godot binary, unknown target, `SKIP_TESTS` in CI, and a deliberately failing test.
  Each stops the build with a clear message.
- **Lint:** `actionlint` and `shellcheck` are clean.
- **CI:** a manual run on `main` built both platforms in about 1 minute (317/317 tests)
  and uploaded the archives as a workflow artifact. The first run downloaded the templates
  and saved the cache. Pushing the tag `v0.1.0-alpha` then restored the cache, built
  in 47 s, and published the
  [0.1.0-alpha pre-release](https://github.com/rodrigopk/boomer_shooter_unity/releases/tag/v0.1.0-alpha).
  The downloaded assets match `SHA256SUMS`.
- **Gotcha:** pushing a workflow file needs a GitHub token with the `workflow` scope
  (`gh auth refresh -h github.com -s workflow`).
- **Spotted, not fixed:** `scenes/levels/debug/debug_torch_keep.tscn` is a stale
  leftover (it references the moved `debug_gate_lever.gd`). Nothing loads it, but
  `all_resources` exports still pack it and log a missing-script error during export.

