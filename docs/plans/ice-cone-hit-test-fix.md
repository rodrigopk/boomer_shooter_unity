# Plan: Ice Cone Hit-Test Fix

- **Status:** Implemented
- **Type:** Bug fix (no new mechanic)
- **Related ADRs:** [ADR-0023](../adr/0023-wand-bag-of-holding-weapon-model.md) (cone cast type and framing),
  [ADR-0018](../adr/0018-centralized-health-lookup.md), [ADR-0030](../adr/0030-combat-telemetry-and-bot-playtests.md) (how we measure it)

## The bug

The player's Ice Cone visibly sweeps through enemies and deals little or no damage.

- To be readable in first person, the cone sprays from **0.45 m below the eye**, tilted
  **18° down** (ADR-0023 framing, `SpellCaster.CONE_ORIGIN_DROP` / `CONE_PITCH_DOWN`).
- `ConeArea.apply_damage_tick()` counts a hit only when the body's **origin point** is
  within the cone's 20° half-angle (`in_cone(origin, forward, body.global_position, ...)`).
- With the crosshair on an enemy 2–3 m away, the cone's axis passes about **23–25° below
  the enemy's centre**, which is outside the half-angle. The cone mesh overlaps the
  enemy's legs on screen while the hit test says "miss".

**Evidence:**
- Human playtest (2026-12-03): both Ice Cone runs were losses. 9 cone damage ticks
  landed in total across both runs.
- Bot runs: until the bot was taught to aim the cone's axis instead of the crosshair, it
  dealt **0** cone damage. Even with that workaround, Ice Cone starts win far less often
  (arena, average bot: 2/9 vs. 16/21 for projectile wands).

## Fix

Test the enemy's **whole body** against the cone, not one point.

1. Add a pure `ConeArea.in_cone_any(origin, forward, points, range, half_angle)`. It
   returns true if any of the points is inside the cone.
2. Add `ConeArea.body_sample_points(body)`. It returns points along the body's vertical
   axis: feet, waist, centre, chest, head. The span comes from the `CollisionShape3D`'s
   capsule height (any other shape falls back to its AABB height; the bare origin when
   there is no shape).
3. `apply_damage_tick()` uses these two functions. A body that overlaps the visual cone
   gets hit, which matches what the player sees.
4. Leave the cone's look (origin drop, 18° tilt, range, angle, damage) unchanged. This is
   a hit-test fix, not a rebalance.
5. Enemy cone casts use the same `ConeArea`, so they get the same correctness fix.
   (Neither enemy archetype casts a cone today.)
6. Remove the bot's cone-aim workaround (`BotPilot._fight`), so the bot aims the Ice Cone
   like a person does: crosshair on the target.

## Alternatives considered

- **Remove the 18° tilt / origin drop.** This fixes the maths but undoes ADR-0023's
  readability framing (the cone reads as a disc when seen end-on). Rejected.
- **Make the hit area a cone-shaped convex collision shape** and trust the physics
  overlap. It's accurate, but it needs a generated mesh shape per cast and changes how
  every cone resolves hits. The axis-sampling fix is smaller and fully unit-testable.
- **Widen the half-angle.** This hides the mismatch at some distances only, and it
  rebalances the spell. Rejected.

## Verification

- GUT: `in_cone_any` cases (any point inside / none inside / out of range), and
  `body_sample_points` spans a capsule's height. Also a regression test: a cone aimed with
  the player's 18° tilt at an enemy 2.5 m ahead now hits.
- Bot batch (`tools/run_bot_matches.sh`) with the workaround removed: Ice Cone-start win
  rates should move close to projectile-wand starts. I'll report the before and after.
- Manual check: the cone damages an enemy you aim at, and still misses one clearly
  outside the beam.

## Out of scope

Ice Cone balance (damage, range, charge drain), cone visuals and art, wand economy.

## Results

Implemented as planned:
- `ConeArea.in_cone_any` and `ConeArea.body_sample_points` (feet, waist, centre,
  chest, head from the `CollisionShape3D` height) now drive `apply_damage_tick()`.
- 7 new GUT tests, including the regression: crosshair on an enemy 2.5 m ahead
  with the player's cone framing. The old centre-point test misses it; the new test hits.
- The bot's cone-aim workaround is removed, so it aims the Ice Cone with the
  crosshair, like a person.

Bot batches, 30 seeded runs per cell, same enemy tuning. "Before" means the old
centre-point hit test with the bot aiming like a person:

| Wins with an Ice Cone start | Before | After |
|---|---|---|
| level_01, novice | 0/14 | 13/14 |
| level_01, average | 2/14 | **14/14** |
| level_01, skilled | 2/14 | 14/14 |
| Arena, novice | 0/9 | 0/9 |
| Arena, average | 0/9 | **5/9** |
| Arena, skilled | 2/9 | 9/9 |

Overall win rate (all wands): level_01 average 0.60 → 1.00. Arena average 0.53 → 0.83,
arena skilled 0.63 → 0.97. Projectile-wand starts are unchanged.

The cone remains the hardest start in the arena for the average bot (5/9 vs 13/13
Firebolt). Its 6 m range is short against casters, which hold 7 m. That is spell
balance, out of scope here.

