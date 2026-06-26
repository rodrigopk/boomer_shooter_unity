extends GutTest

## Tests for the pure fall-damage math (ADR-0025). The math is exposed as static
## functions so it is testable without a physics world, like the enemy AI movement
## math (test_enemy_ai_states.gd). The landing-detection glue in player.gd / enemy.gd
## is integration-tested via manual playtest, like the rest of those scripts.

const FallDamageScript = preload("res://scripts/components/fall_damage.gd")

const PLAYER_JUMP := 4.5  # player.gd jump_velocity
const PLAYER_HP := 100


# ── safe_impact_speed ─────────────────────────────────────────────────────────

func test_safe_speed_uses_base_floor_for_a_normal_jumper() -> void:
	# jump 4.5 + margin 1.5 = 6.0, which ties the 6.0 base floor.
	assert_almost_eq(FallDamageScript.safe_impact_speed(PLAYER_JUMP), 6.0, 0.001, "normal jumper's safe speed should be the 6.0 base")


func test_safe_speed_rises_with_a_higher_jump_powerup() -> void:
	# A jump-height powerup (e.g. 2x jump) must raise the threshold in lockstep so
	# the boosted jump still lands harmlessly.
	assert_almost_eq(FallDamageScript.safe_impact_speed(9.0), 10.5, 0.001, "doubled jump should lift the safe threshold to jump + margin")


func test_safe_speed_floors_at_base_for_non_jumpers() -> void:
	# Enemies pass jump_velocity 0.0 and must still get the base headroom.
	assert_almost_eq(FallDamageScript.safe_impact_speed(0.0), 6.0, 0.001, "a non-jumping actor should fall back to the base safe speed")


# ── damage_for_speed ──────────────────────────────────────────────────────────

func test_normal_jump_landing_deals_no_damage() -> void:
	assert_eq(FallDamageScript.damage_for_speed(PLAYER_JUMP, PLAYER_HP, PLAYER_JUMP), 0, "a normal jump landing should never hurt")


func test_landing_exactly_at_threshold_deals_no_damage() -> void:
	assert_eq(FallDamageScript.damage_for_speed(6.0, PLAYER_HP, PLAYER_JUMP), 0, "a landing exactly at the safe threshold should be free")


func test_damage_scales_linearly_above_threshold() -> void:
	# (10 - 6) * 5 = 20 ; (14 - 6) * 5 = 40
	assert_eq(FallDamageScript.damage_for_speed(10.0, PLAYER_HP, PLAYER_JUMP), 20, "a ~5m fall should cost ~20 HP")
	assert_eq(FallDamageScript.damage_for_speed(14.0, PLAYER_HP, PLAYER_JUMP), 40, "a ~10m fall should cost ~40 HP")


func test_upward_velocity_is_safe() -> void:
	# Negative impact speed means the actor is still rising; never damage.
	assert_eq(FallDamageScript.damage_for_speed(-3.0, PLAYER_HP, PLAYER_JUMP), 0, "upward (negative) speed should deal no damage")


func test_damage_scales_with_max_health() -> void:
	# Same impact, half the HP pool → half the damage (same fraction of HP lost).
	var full: int = FallDamageScript.damage_for_speed(14.0, 100, 0.0)
	var half: int = FallDamageScript.damage_for_speed(14.0, 50, 0.0)
	assert_eq(full, 40, "100 HP actor takes the reference damage")
	assert_eq(half, 20, "50 HP actor takes half the damage for the same fall")


func test_higher_jump_powerup_keeps_boosted_jump_harmless() -> void:
	# A 2x jump lands at ~9 m/s; with the derived threshold (10.5) it must be free.
	assert_eq(FallDamageScript.damage_for_speed(9.0, PLAYER_HP, 9.0), 0, "a powered-up jump landing should still deal no damage")
	# ...but the same 9 m/s impact WITHOUT the powerup (normal jump strength) hurts.
	assert_gt(FallDamageScript.damage_for_speed(9.0, PLAYER_HP, PLAYER_JUMP), 0, "a 9 m/s fall for a normal jumper is a real fall and should hurt")


func test_damage_is_monotonic_in_impact_speed() -> void:
	var prev: int = 0
	for speed in [6.0, 8.0, 10.0, 14.0, 20.0]:
		var dmg: int = FallDamageScript.damage_for_speed(speed, PLAYER_HP, PLAYER_JUMP)
		assert_true(dmg >= prev, "damage should never decrease as impact speed grows (speed %s)" % speed)
		prev = dmg
