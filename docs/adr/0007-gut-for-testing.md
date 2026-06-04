# ADR-0007: Use GUT for testing, run from the command line

- **Status:** Accepted
- **Date:** 2026-06-04

## Context

The project uses TDD as a core methodology: single-responsibility scripts should
have all their public methods tested, run quickly, and integrate with a
command-line workflow for fast feedback. Godot has a few testing options,
notably **GUT (Godot Unit Test)** and **GdUnit**.

## Decision

We will use **GUT (Godot Unit Test)** as the testing framework, installed under
`addons/gut/`, and run it **from the command line** (headless) for the TDD loop,
e.g.:

```
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit
```

Tests live in `res://test`. (Exact flags track the installed GUT version — see
`docs/DEV_SETUP.md`.)

## Alternatives considered

- **GdUnit** — more features (JUnit/HTML reports, an official GitHub Action),
  but heavier; GUT has a much simpler, more approachable workflow that fits a
  small MVP and a gamedev newcomer.
- **No formal framework / manual testing** — incompatible with the project's TDD
  commitment and slow to give regression confidence.

## Consequences

- Fast, scriptable, command-line test runs suitable for TDD.
- Simple workflow lowers the barrier for someone new to gamedev testing.
- Fewer built-in reporting/CI conveniences than GdUnit; can be revisited if CI
  reporting needs grow.
