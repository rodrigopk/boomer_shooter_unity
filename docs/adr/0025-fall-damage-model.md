# ADR-0025: Fall damage model

- **Status:** Accepted
- **Date:** 2026-06-26

## Context

Both `Player` and `Enemy` are `CharacterBody3D` nodes that already integrate gravity
each frame (`velocity.y -= _gravity * delta` while `not is_on_floor()`), but landing
from any height is currently free. We want falls to matter for traversal — dropping off
a high ledge should hurt — without punishing ordinary movement.

Forces and constraints:

- **Normal jumps must stay harmless.** A jump launches at `jump_velocity = 4.5` m/s and,
  returning to the same floor, lands at ~4.5 m/s. With `default_gravity = 9.8`, a free
  fall reaches `v = √(2·g·h)`, so ~6 m/s ≈ 1.8 m and ~14 m/s ≈ 10 m. The "safe" landing
  speed must therefore sit **above** the jump landing speed.
- **Future powerups.** We may later add powerups that raise jump height or move speed. A
  hardcoded safe-speed ceiling would wrongly damage a powered-up jump (a 2× jump lands at
  ~9 m/s). The threshold must track the actor's *current* jump strength. Move-speed
  powerups are irrelevant to falling and must not interfere.
- **Actors differ in HP.** The player has 100 HP; enemies have 30–50 HP (`EnemyData`). A
  flat absolute damage number that feels right for the player is disproportionately lethal
  to low-HP enemies.
- **Project principles:** statically-typed GDScript (ADR-0005), reusable single-responsibility
  components (ADR-0003), decoupling via the shared `Health` component and signals
  (ADR-0002), TDD with GUT (ADR-0007), and MVP scope discipline. This is a small new
  *mechanic* layered on existing physics and the existing damage path, not a new system.

## Decision

We will model fall damage from **vertical impact speed at landing**, applied through the
existing `Health.take_damage()` path, using a single shared pure-static helper.

1. **Impact speed.** Each airborne frame, an actor records its downward speed
   (`-velocity.y`) *before* `move_and_slide()` resolves the floor collision (which would
   otherwise zero it). On the airborne → grounded transition that recorded value is the
   impact speed (speed grows monotonically under gravity, so the last airborne frame ≈ the
   landing speed).

2. **Safe threshold, derived per actor — not hardcoded.**
   `safe = max(jump_velocity + SAFE_MARGIN, BASE_SAFE_SPEED)`, with
   `SAFE_MARGIN = 1.5` m/s and `BASE_SAFE_SPEED = 6.0` m/s. A jump lands at ~`jump_velocity`,
   so adding a margin keeps any jump — including a future higher-jump powerup — harmless,
   because the threshold rises in lockstep with the landing speed the bigger jump produces.
   `BASE_SAFE_SPEED` is a floor so small step-downs and non-jumping actors get headroom.
   The player passes its live `jump_velocity` (4.5 today → safe 6.0); enemies don't jump
   and pass `0.0` → safe 6.0.

3. **Damage curve, scaled to max health.** Above the threshold, damage is linear in the
   excess speed: `(impact_speed − safe) × DAMAGE_PER_SPEED`, with `DAMAGE_PER_SPEED = 5.0`
   HP per m/s, calibrated against a `REFERENCE_HEALTH` of 100. The result is then scaled by
   `max_health / REFERENCE_HEALTH`, so a fall removes the same *fraction* of HP from any
   actor. Example player falls: ~5 m ≈ 20, ~10 m ≈ 40, ~20 m ≈ 69 of 100.

4. **Shared pure helper.** The math lives in `scripts/components/fall_damage.gd`
   (`class_name FallDamage extends RefCounted`) as static, side-effect-free functions
   `safe_impact_speed(jump_velocity)` and `damage_for_speed(impact_speed, max_health,
   jump_velocity)`. This mirrors how the enemy AI movement math is exposed as static
   functions (ADR-0021) so it is unit-testable without a physics world. `Player` and `Enemy`
   each keep their own tiny landing-detection block in `_physics_process` (their movement
   loops are already separate) and call the helper, applying the result via their `Health`
   component with `source = null` so a fall never reads as an attacker (no false aggro).

## Alternatives considered

- **Hardcoded safe-speed constant (no per-actor derivation)** — simplest, but a future
  jump-height powerup would land above the constant and wrongly deal damage. Deriving the
  threshold from `jump_velocity` costs one parameter and removes that trap.
- **Flat absolute damage for everyone (no max-health scaling)** — rejected: a number tuned
  for the 100-HP player is disproportionately lethal to 30–50 HP enemies. Scaling to
  `max_health` keeps the *feel* (percentage of HP lost) consistent across actors.
- **Quadratic / kinetic-energy curve (damage ∝ v²)** — more physically "real," but harder
  to reason about and tune for "not too extreme, not negligible." Linear-in-excess-speed is
  predictable and easy to adjust via two constants.
- **A `FallDamage` component node attached to each actor** — more Godot-idiomatic for
  stateful behaviour, but the state we need (per-frame `velocity.y`, `is_on_floor()`) lives
  on the body and is awkward to observe from a child each frame. A pure helper plus a few
  lines in each body is smaller and directly testable.
- **Add fall-damage tuning to `EnemyData`** — rejected for now: fall physics are
  faction/archetype-agnostic, so per-enemy fields would be noise. The shared constants are
  the single source of truth; this can be revisited if a specific enemy needs to differ.

## Consequences

- **Benefit:** falls become a real traversal consideration for the player and can kill
  enemies knocked or lured off high ledges, with one rule governing everyone.
- **Benefit:** the curve is fully described by three constants (`BASE_SAFE_SPEED`,
  `SAFE_MARGIN`, `DAMAGE_PER_SPEED`) plus `REFERENCE_HEALTH`, so tuning is a value change,
  not a logic change — and the pure helper is exhaustively unit-tested.
- **Benefit:** robust to future jump-height and move-speed powerups by construction;
  documented and test-covered so the guarantee doesn't silently regress.
- **Neutral:** no new autoload and no new `event_bus` signal — damage flows through the
  existing `Health` component, so the HUD and `GameState` death handling work unchanged.
- **Downside:** impact speed is sampled from the last airborne physics frame rather than the
  exact collision instant, so it can under-read by up to one frame's worth of gravity
  (~0.16 m/s at 60 Hz) — negligible for this curve.
- **Downside:** the landing-detection block is duplicated (a few lines) in `player.gd` and
  `enemy.gd` because their movement loops are independent; we accept this over forcing a
  shared movement base class, and keep the *math* — the part worth testing — in one place.

---

> **Status values:** `Proposed` · `Accepted` · `Rejected` ·
> `Superseded by ADR-XXXX` · `Deprecated`.
> Once an ADR is `Accepted`, its body is immutable — the only edit allowed is
> updating the Status line. To reverse a decision, write a new ADR.
