# AGENTS.md

The operating guidelines for AI coding agents on this project live in
[`CLAUDE.md`](CLAUDE.md). It is the single source of truth: read it at the start of
every session and follow it as written. This file exists so tools that look for
`AGENTS.md` find it; don't add rules here, add them to `CLAUDE.md`.

Quick orientation:

- Project overview, controls and setup: [`README.md`](README.md)
- Docs to read before any non-trivial change, plus every ADR and plan: [`docs/INDEX.md`](docs/INDEX.md)
- Run the tests from `boomer-shooter-game/`:
  `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit`
