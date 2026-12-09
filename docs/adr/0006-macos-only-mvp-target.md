# ADR-0006: Target macOS only for the MVP

- **Status:** Superseded by ADR-0032
- **Date:** 2026-06-04

## Context

The MVP is built and played on the developer's machine (macOS). Supporting
multiple platforms early (Windows, Linux, web) adds export configuration,
testing surface, and input/display edge cases that compete with limited MVP time
(a 4-week plan — see `MVP_TIMELINE.md`).

## Decision

We will target **macOS only** for the MVP. Cross-platform export is explicitly
deferred until after the MVP proves the core game.

## Alternatives considered

- **Cross-platform from day one** — broader reach, but multiplies setup, export
  presets, and per-platform testing during the phase where the priority is
  proving the gameplay.
- **Web (HTML5) export early** — easy to share, but introduces its own rendering
  and performance constraints that could distort early technical choices.

## Consequences

- Setup, testing, and tooling target a single platform, maximizing MVP velocity.
- Some platform-specific assumptions may accumulate and need revisiting when
  cross-platform support is added later.
- No early signal on non-macOS performance or input quirks.
