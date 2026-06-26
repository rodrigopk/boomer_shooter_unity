class_name FallDamage
extends RefCounted

## Pure fall-damage math shared by Player and Enemy (both CharacterBody3D), per
## ADR-0025. Static + side-effect-free so it is unit-testable without a physics
## world, mirroring the enemy AI movement math (ADR-0021).

# Floor for the safe threshold (m/s, downward), so small step-downs and non-jumping
# actors (enemies) get headroom. ~6 m/s is a free fall of ~1.8 m.
const BASE_SAFE_SPEED: float = 6.0
# Buffer added on top of an actor's jump landing speed. A jump lands at ~jump_velocity;
# this margin keeps powered-up (higher) jumps harmless without a hardcoded ceiling.
const SAFE_MARGIN: float = 1.5
# HP lost per m/s above the safe threshold, calibrated for REFERENCE_HEALTH.
const DAMAGE_PER_SPEED: float = 5.0
# The actor size the curve is tuned against; damage scales linearly from here.
const REFERENCE_HEALTH: int = 100


## The fastest landing that is still harmless for an actor, given its current jump
## velocity. Derived (not hardcoded) so future jump-height powerups raise the
## threshold in lockstep with the higher landing speed they produce.
static func safe_impact_speed(jump_velocity: float) -> float:
	return maxf(jump_velocity + SAFE_MARGIN, BASE_SAFE_SPEED)


## Damage for an impact, scaled to the actor's max health so a fall removes the
## same fraction of HP from any actor. Returns 0 for safe landings. jump_velocity
## is the actor's *current* jump strength (0.0 for non-jumping actors like enemies).
static func damage_for_speed(impact_speed: float, max_health: int, jump_velocity: float) -> int:
	var safe: float = safe_impact_speed(jump_velocity)
	if impact_speed <= safe:
		return 0
	var base: float = (impact_speed - safe) * DAMAGE_PER_SPEED
	return int(round(base * max_health / float(REFERENCE_HEALTH)))
