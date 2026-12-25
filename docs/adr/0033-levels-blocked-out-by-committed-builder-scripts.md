# ADR-0033: Levels blocked out by committed builder scripts

- **Status:** Proposed
- **Date:** 2026-12-25

## Context

Levels so far were built in the Godot editor, either by the human or by the agent as
delegated editor work. Torch Keep was the agent's work. Its geometry lives only in the
saved `.tscn`, with large baked `ArrayMesh` arrays for the spiral stair. Nothing records
how it was made, so it can't be regenerated, and diffs of it are hard to review.

The first real level, the Undercroft ([map plan](../plans/level-1-dungeon-entrance-map.md)),
is about three times Torch Keep's floor area. It has 13 areas, around 150 wall, floor and
ramp boxes, two stairs, three gates, two levers and 21 enemies. Its layout comes from an
approved 2D map on a 1 m grid. The first blockout will need several rebuild, playtest and
fix rounds: bot playtests, ray probes, screenshots.

Constraints:

- **Text-first division of labour:** the agent owns text, and the human owns editor work
  unless delegated (`CLAUDE.md`).
- **Scene references:** editor-wired `@export` NodePaths (ADR-0019).
- **Builder runtime:** a `-s` SceneTree script can't compile scripts that reference the
  autoloads (`EventBus`, `Log`). So the builder has to run as a normal scene.

## Decision

We will block out new levels with a **committed builder scene** under
`boomer-shooter-game/tools/levels/`, for example `build_undercroft.tscn` with its `.gd`.

- **How it runs:** `godot --headless --path boomer-shooter-game res://tools/levels/<builder>.tscn`.
- **What it does:** it builds the level's node tree from layout data in the script, sets
  every node's `owner`, packs it, and saves the level `.tscn`, plus the level's bot route
  when there is one.
- **Pure geometry helpers** (wall segments around openings, ramp transforms, UV scale)
  live in a separate `LevelGeometry` script and are unit-tested with GUT.
- **Generated, then hand-owned:** the saved `.tscn` is the playable level and is
  committed like any scene. The builder is the source of truth only until the human starts
  hand-editing that scene. After that, it is re-run only with the human's OK.
- **Not shipped:** `tools/*` is excluded from exports.

## Alternatives considered

- **Hand-build in the editor**, by the human or through delegated editor scripting, the
  way Torch Keep was made. This is fine for small rooms. At this size it's slow to
  iterate, impossible to regenerate, and its diffs are huge baked arrays.
- **Runtime procedural levels**, where nodes are generated in `_ready`. That makes the
  level invisible and uneditable in the editor, breaks ADR-0019's editor-wired references,
  and moves load-time cost into play.
- **An external level format** (TrenchBroom/Qodot, or a Doom-style map editor). It adds
  a third-party dependency and importer for one level. We could reconsider it if levels
  multiply.

## Consequences

- **Easier:** the level can be rebuilt from reviewable text after any layout change. Its
  geometry rules (wall thickness, tile scale, safe drop height) are enforced in one place,
  and the bot route stays in step with the geometry.
- **Harder:** the human's editor changes and the builder can drift apart, so the builder
  rule above has to be followed. The builder is extra code to maintain. Its layout data
  is less visual than the editor, which is why the 2D map artifact stays the visual
  reference.
- **Accepted downside:** a regenerated `.tscn` changes node `unique_id`s and resource ids,
  so its diffs are large. Review the builder diff and the in-game screenshots instead.
