# ADR-0027: Aseprite as the art source format, imported via Aseprite Wizard

- **Status:** Accepted
- **Date:** 2026-08-07

## Context

The MVP has run entirely on procedural placeholder art: enemies are `Sprite3D`
nodes pointing at `icon.svg`, and the weapon viewmodel is drawn procedurally
([ADR-0022](0022-weapon-viewmodel-procedural-2d-overlay.md)). Moving to authored
pixel art forces two coupled choices: what the **committed source format** is,
and how those files **get into Godot** as animations.

Godot has no native `.aseprite` importer. The realistic options are a
hand-managed pile of PNG sprite sheets, or an editor addon that drives an
external tool. The relevant constraints:

- Animation needs per-frame timing and named cycles (walk / attack / death),
  not just a grid of images.
- `CLAUDE.md` splits ownership: the human drives GUI tools, the agent owns text.
  A tool with a CLI the import step can script fits that split.
- The human has purchased an Aseprite licence.

Research and the full tool comparison are in
[`../tooling/pixel-art-tooling.md`](../tooling/pixel-art-tooling.md).

## Decision

We will use **Aseprite** as the canonical pixel-art authoring tool, and commit
`.aseprite` files under `assets/` as the **source of truth** for sprites and
textures. Exported PNGs are build artifacts derived from them, not the master
copy.

We will adopt the **Godot Aseprite Wizard** editor addon (v9.8.0-4 for Godot 4)
under `addons/`, to import `.aseprite` files into `SpriteFrames`,
`AnimatedSprite2D` / `AnimatedSprite3D` and `AnimationPlayer`. Each Aseprite
**tag** becomes a named Godot animation, and Aseprite's per-frame durations are
converted to Godot FPS.

This makes the **Aseprite CLI binary a required development dependency**, in the
same class as GUT ([ADR-0007](0007-gut-for-testing.md)): the addon shells out to
it, so re-importing art is impossible without Aseprite installed. It must be
documented in `docs/DEV_SETUP.md`, including the macOS path — the binary lives
*inside* the `.app` bundle, which the addon needs configured explicitly.

## Alternatives considered

- **Hand-managed PNG sprite sheets** — no external dependency, but frame timing
  and animation names have to be re-entered in Godot by hand and then kept in
  sync with the source file. Drift is near-certain, and it is exactly the
  repetitive editor work the human/agent split is meant to avoid.
- **Pixelorama** — free, actively developed, and built in Godot, so the UI would
  be familiar. Rejected because there is no equivalent importer path: it would
  put us back on hand-managed sheets. Still recommended as a zero-cost way to
  evaluate whether pixel art suits the human before committing.
- **LibreSprite** — free fork of Aseprite, but frozen at the 2016 fork point
  (no tilemaps, slices, or reference images), and using its CLI as a substitute
  for Aseprite's is an unsupported path.

## Consequences

- Animation timing and cycle names are authored once, in Aseprite, and survive
  into Godot without manual re-entry.
- The addon is **development-only**. Removing it later leaves already-imported
  `SpriteFrames` and animations working, so this is cheap to reverse.
- Contributors — and any future CI — cannot re-import art without an Aseprite
  install. The project now has a paid tool in its development path.
- `.aseprite` files are binary, so art changes are not diffable in git and
  cannot be merged. Art edits must be serialised, not made in parallel.
- The addon is effectively a single-maintainer project (227 commits from the
  author, 7 from the next-largest contributor). If it stalls, the fallback is
  exporting sheets via the Aseprite CLI directly and wiring `SpriteFrames` by
  hand — degraded, but not blocking.
