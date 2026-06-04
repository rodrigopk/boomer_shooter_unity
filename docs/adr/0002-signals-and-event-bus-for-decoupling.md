# ADR-0002: Decouple systems via signals and an `event_bus` autoload

- **Status:** Accepted
- **Date:** 2026-06-04

## Context

The player, enemies, and UI need to react to each other (damage dealt, death,
HP/mana changes, win/lose). Wiring these as direct method calls between nodes
creates tight coupling: nodes must hold references to one another, and a change
in one system ripples into several. Godot provides **signals** (a built-in
observer/event mechanism: a node emits a named signal and any listener can
connect to it without the emitter knowing who listens) and supports **autoload
singletons** (globally accessible nodes loaded at startup).

## Decision

We will favour **Godot signals over direct cross-node calls**, and route
cross-system events through a global **`event_bus` autoload singleton**. Systems
emit and listen on the shared bus rather than holding direct references to one
another.

## Alternatives considered

- **Direct node references / method calls** — simplest for two nodes, but
  couples systems tightly and scales badly as player/enemy/UI interactions grow.
- **A polling/manager that queries state each frame** — wastes work and
  reintroduces central coupling; signals are event-driven and idiomatic in
  Godot.

## Consequences

- Systems stay loosely coupled and independently testable; UI can react to
  gameplay without gameplay knowing the UI exists.
- A shared global bus can become a "junk drawer" if undisciplined — signal names
  and payloads must be kept meaningful and documented.
- Event-driven flow is slightly harder to trace than a direct call chain.
