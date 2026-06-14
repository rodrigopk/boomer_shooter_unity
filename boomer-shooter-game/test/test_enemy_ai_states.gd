extends GutTest

## Tests for the pure movement math used by the enemy AI states (ADR-0021).
## The math is exposed as static functions so it is testable without a physics
## world; the stateful glue (transitions, firing, LOS) is integration-tested via
## manual playtest, like the rest of enemy.gd.

const StrafeStateScript = preload("res://scenes/enemies/states/strafe_state.gd")
const FleeStateScript = preload("res://scenes/enemies/states/flee_state.gd")


# ── StrafeState.tangential_velocity ───────────────────────────────────────────

func test_strafe_velocity_is_perpendicular_to_player_direction() -> void:
	var from := Vector3.ZERO
	var player := Vector3(10.0, 0.0, 0.0)
	var v: Vector3 = StrafeStateScript.tangential_velocity(from, player, 1, 5.0)
	var to_player := player - from
	assert_almost_eq(v.dot(to_player), 0.0, 0.001, "strafe velocity should be perpendicular to the player direction")


func test_strafe_velocity_has_requested_speed_and_no_vertical() -> void:
	var v: Vector3 = StrafeStateScript.tangential_velocity(Vector3.ZERO, Vector3(0.0, 0.0, 8.0), 1, 4.0)
	assert_almost_eq(v.length(), 4.0, 0.001, "strafe velocity magnitude should equal strafe_speed")
	assert_almost_eq(v.y, 0.0, 0.001, "strafe velocity should stay horizontal")


func test_strafe_orbit_sign_reverses_direction() -> void:
	var player := Vector3(6.0, 0.0, 0.0)
	var cw: Vector3 = StrafeStateScript.tangential_velocity(Vector3.ZERO, player, 1, 3.0)
	var ccw: Vector3 = StrafeStateScript.tangential_velocity(Vector3.ZERO, player, -1, 3.0)
	assert_almost_eq(cw.x, -ccw.x, 0.001, "flipping orbit sign should reverse the strafe direction (x)")
	assert_almost_eq(cw.z, -ccw.z, 0.001, "flipping orbit sign should reverse the strafe direction (z)")


# ── FleeState.flee_velocity ───────────────────────────────────────────────────

func test_flee_velocity_points_away_from_player() -> void:
	var from := Vector3(0.0, 0.0, 0.0)
	var player := Vector3(5.0, 0.0, 0.0)
	var v: Vector3 = FleeStateScript.flee_velocity(from, player, 3.0)
	assert_gt(v.dot(from - player), 0.0, "flee velocity should point away from the player")


func test_flee_velocity_has_requested_speed_and_no_vertical() -> void:
	var v: Vector3 = FleeStateScript.flee_velocity(Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.0, 4.0), 2.5)
	assert_almost_eq(v.length(), 2.5, 0.001, "flee velocity magnitude should equal flee speed")
	assert_almost_eq(v.y, 0.0, 0.001, "flee velocity should stay horizontal")
