# ADR-0021: Reusable state-machine component for enemy AI

- **Status:** Accepted
- **Date:** 2026-06-14

## Context

`enemy.gd` currently drives all AI from a single per-frame decision tree in
`_update_horizontal_velocity()`: it measures distance to the player, then branches on
`data.attack_projectile` into `_melee_movement()` (beeline + contact hit) or
`_ranged_movement()` (hold `preferred_distance` + fire). There is one boolean,
`_is_chasing`, standing in for "mode".

We want richer, mode-dependent behaviour:

- the **melee chaser** should *circle/strafe* the player once close, rather than beelining,
  to dodge projectiles; and
- the **ranged caster** should *flee to cover* when shot — break line-of-sight, stop firing,
  then resume attacking once safe.

These are not one-off conditionals: each behaviour has its own enter/exit work (pick an orbit
direction, latch a flee target, start/stop firing), its own per-frame movement, and its own
transition rules (close enough → strafe; took damage → flee; cover reached → resume). Bolting
more flags and nested `if`s onto `_update_horizontal_velocity()` would make the single hottest
function in the enemy hard to read, hard to test in isolation, and easy to break when adding the
next behaviour. A behaviour is a unit with a clear identity; the code should reflect that.

Constraints: Godot 4.x, statically-typed GDScript (ADR-0005), data-driven tuning via `.tres`
(ADR-0004), decoupling via signals (ADR-0002), small single-responsibility scripts, and
TDD with GUT (ADR-0007). MVP scope discipline (no brand-new *mechanics*) — this is structuring
existing enemy behaviour, plus tactical movement on the two existing enemies.

## Decision

We will introduce a small **reusable finite-state-machine component** and express each enemy
behaviour as a discrete **state**:

- **`scripts/components/state_machine.gd`** — `class_name StateMachine extends Node`. Holds a
  registry of named states and the `current` state, exposes `add_state(name, state)`,
  `start(name)`, `transition_to(name)`, and `physics_update(delta)` (which dispatches to the
  current state). Emits `signal state_changed(from: String, to: String)`. It is host-agnostic:
  it knows nothing about enemies.
- **`scripts/components/state.gd`** — `class_name State extends Node`. The base class with
  virtual `enter()`, `exit()`, and `physics_update(delta)`, and a back-reference to its
  `machine`. Concrete states override the virtuals.

Enemy-specific states (e.g. `ChaseState`, `StrafeState`, `RepositionState`, `FleeState`) live
under `scenes/enemies/states/`, hold a typed reference to their `Enemy` host, and set the host's
`velocity` (reusing existing helpers). `enemy.gd` **composes** a `StateMachine` — it builds and
registers the appropriate state set in code based on `data.attack_projectile`, starts it, and in
`_physics_process()` calls `state_machine.physics_update(delta)` before its single
`move_and_slide()`. Transition triggers stay where the information lives (e.g. the enemy connects
the `Health` component's damage signal and asks the machine to `transition_to("flee")`).

The generic `StateMachine`/`State` pair is the reusable pattern; the concrete states are content.

## Alternatives considered

- **Keep the inline decision tree, add flags/`if`s** — rejected: each new behaviour multiplies
  the branching in one function, enter/exit logic has nowhere clean to live, and the behaviours
  cannot be unit-tested without standing up a full physics scene. This is exactly the
  drift/coupling the project's "small single-responsibility scripts" principle warns against.
- **An enum + `match` inside `enemy.gd` (no separate component)** — lighter to scaffold, but the
  states still share `enemy.gd`'s scope, enter/exit handling is manual, and nothing is reusable
  by a future actor (boss, ally). The reusable component is barely more code and gives clean
  per-state isolation and independent tests.
- **A third-party behaviour-tree addon** — rejected: adds an external dependency (against our
  addon-minimalism) and is far heavier than two enemies with a handful of states each need.
- **State objects as plain `RefCounted` (not nodes)** — workable, but `Node` states compose
  naturally as children, are visible in the remote tree for debugging, and match Godot's common
  FSM idiom; the node overhead is negligible for a few states per enemy.

## Consequences

- **Benefit:** each behaviour is an isolated unit with its own enter/exit/update — readable,
  independently testable (assert a state's chosen velocity from mock host + data, no physics
  step), and safe to extend without touching sibling states.
- **Benefit:** `enemy.gd` shrinks to wiring (build machine, route triggers) and stops being a
  growing branch pile; the FSM is reusable for future actors.
- **Benefit:** transitions are explicit and observable via `state_changed` (and `Log.write`),
  aiding debugging through `logs/game.log`.
- **Downside:** more files and one more indirection than a single function — a deliberate trade
  for isolation; we accept it because behaviour count is about to grow.
- **Downside / boundary:** the `StateMachine`/`State` base must stay generic — enemy specifics
  must not leak into it; that genericity is the seam that keeps it reusable. Concrete states may
  depend on `Enemy`, the base may not.
- **Neutral:** no new autoload, no new cross-system signal on the `event_bus`; `state_changed`
  is a local component signal (consistent with ADR-0002). Tuning values for the new behaviours
  are additive `EnemyData` fields (ADR-0004), not hardcoded.
