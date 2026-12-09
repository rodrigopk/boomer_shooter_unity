# ADR-0032: Alpha release builds — headless export, build script, GitHub Releases

- **Status:** Accepted
- **Date:** 2026-12-08
- **Supersedes:** [ADR-0006](0006-macos-only-mvp-target.md) (macOS-only target), now that the MVP is done

## Context

The MVP is complete and the game is in **alpha**. We want playable **macOS and Linux**
builds that testers can download, produced the same way every time.

What we have today:

- A macOS export preset (`export_presets.cfg`) and a manual, editor-driven export
  ([DEV_SETUP.md §6](../DEV_SETUP.md)). Output goes to the gitignored `export/`.
- ADR-0006 limited the MVP to macOS and deferred other platforms until after the MVP.
- The repo is public on GitHub, with Actions enabled (free minutes for public repos).
- Godot can export without the editor UI: `godot --headless --export-release "<preset>" <path>`.
  This needs **export templates** (prebuilt engine runtimes) for the exact editor version,
  4.6.3.
- macOS export, including ad-hoc code signing, runs on any OS, so one Linux machine can
  build both platforms.
- We have no Apple Developer account, so macOS builds cannot be **notarized**. Gatekeeper
  blocks unnotarized downloaded apps until the user allows them.
- A clean checkout currently has a broken Aseprite Wizard addon. The root `.gitignore`
  rule `export/` also matches `addons/AsepriteWizard/export/`, so `export_plugin.gd`
  was never committed and the plugin fails to load. Game art is unaffected: it uses the
  committed PNG/`.res` exports, and `.aseprite` sources use the addon's no-op importer.
  Tests pass on a clean clone.

Built binaries should not live in git. They are large, change on every build, and are
never diffed or merged.

## Decision

We will produce release builds **from the command line**, with **one build script** that
runs identically on a developer machine and in CI. CI publishes builds to **GitHub
Releases**.

1. **Platforms:** macOS (universal `.app`, zipped) and Linux (x86_64). Both are exported
   by Godot's headless exporter from committed presets in `export_presets.cfg`.
2. **Version:** `application/config/version` in `project.godot` is the single source of
   truth (e.g. `0.1.0-alpha`). A release tag is `v` + that version (`v0.1.0-alpha`). The
   build fails if they disagree.
3. **Godot version pin:** `tools/godot-version.txt` (e.g. `4.6.3`). The build script and
   CI both read it, so local and CI builds use the same engine and templates.
4. **`tools/build.sh`** is the only build entry point:
   import → run GUT (refuse to package on failure) → export each preset → package
   `boomer-shooter-<version>-macos.zip` and `boomer-shooter-<version>-linux-x86_64.tar.gz`
   plus `SHA256SUMS` into `export/<version>/`.
5. **`tools/install_godot.sh`** downloads the pinned official Godot binary and its export
   templates from the Godot GitHub releases. CI uses it; developers may use it.
6. **CI:** `.github/workflows/release.yml` on Ubuntu. On a `v*` tag push it runs
   `tools/build.sh` and creates a GitHub **pre-release** with the archives, using the
   runner's built-in `gh` CLI and `GITHUB_TOKEN`. A manual run (`workflow_dispatch`) builds
   and uploads the archives as workflow artifacts without publishing a release. No
   third-party Actions beyond GitHub's own (`actions/checkout`, `actions/cache`,
   `actions/upload-artifact`).
7. **macOS signing for alpha:** ad-hoc (Godot's built-in codesign), no notarization. The
   release notes and README tell testers how to allow the app. Notarization gets its own
   ADR when a paid Apple account exists.
8. **Distribution:** GitHub Releases only for now. Itch.io (via `butler`) can be added
   later as one extra CI step.

## Alternatives considered

- **Commit builds to the repo** (or Git LFS). Bloats history permanently, and LFS adds
  bandwidth quotas. Releases exist for exactly this. Rejected.
- **Local-only script, no CI.** Simpler, but builds depend on whatever is on one laptop
  and are not tied to a tag. The user wants CI now. Rejected.
- **Third-party Godot CI actions** (`barichello/godot-ci` container,
  `chickensoft-games/setup-godot`, `firebelley/godot-export`). These are common and work
  well, but each is a dependency we don't control, and the export logic would live in CI
  YAML instead of a script we can run locally. Downloading the official binary is about
  ten lines of shell. Rejected for now. Easy to adopt later if our script becomes a burden.
- **macOS runner for the macOS build.** Needed only for notarization through Xcode tools,
  which we can't do yet. macOS minutes also cost 10× on private repos. Rejected for alpha.
- **Keep ADR-0006 (macOS only).** That ADR was scoped to the MVP, which is done. Linux
  costs one preset, and the GL Compatibility renderer targets OpenGL 3.3, which Linux
  drivers support well.

## Consequences

- One command (`tools/build.sh`) makes a release-quality build anywhere. CI is a thin
  wrapper around it, so CI failures can be reproduced locally.
- Every release is tied to a tag and a version, gated on green tests, and has checksums.
- The macOS build is unnotarized. Testers must allow it once (*Privacy & Security → Open
  Anyway*, or `xattr -dr com.apple.quarantine`). That's acceptable for alpha testers and
  not for a public launch.
- Linux becomes a supported platform. Bugs that only show up on Linux are now in scope,
  and someone has to smoke-test the Linux build. The agent's Linux machine can do that.
- Export templates are a large download. CI caches them by Godot version, so only a
  version bump re-downloads them.
- Upgrading Godot means editing `tools/godot-version.txt` along with the editor.
- Fixing the `.gitignore` rule and committing the missing addon folder repairs clean
  checkouts. That also helps any future contributor.
- Windows is still out of scope. Adding it later is one more preset and archive.
