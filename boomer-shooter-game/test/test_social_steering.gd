extends GutTest

## Tests for the pure neutral-avoid separation steering (ADR-0024).
## Enemy.separation_velocity is static and takes plain positions, so it is testable
## without a physics world — mirroring the tangential_velocity / in_cone convention
## (ADR-0021). The group scans, assist signalling, and socialize pacing are stateful
## glue, integration-tested by manual playtest.

const EnemyScript = preload("res://scenes/enemies/enemy.gd")


func test_no_neighbours_yields_no_push() -> void:
	var v := EnemyScript.separation_velocity(Vector3.ZERO, [], 3.0, 4.0)
	assert_eq(v, Vector3.ZERO, "with nobody nearby there is nothing to avoid")


func test_neighbour_outside_radius_is_ignored() -> void:
	var v := EnemyScript.separation_velocity(Vector3.ZERO, [Vector3(10.0, 0.0, 0.0)], 3.0, 4.0)
	assert_eq(v, Vector3.ZERO, "a neighbour beyond the radius should not push")


func test_pushes_away_from_a_close_neighbour() -> void:
	# Neighbour to the +X side → push points toward -X.
	var v := EnemyScript.separation_velocity(Vector3.ZERO, [Vector3(1.0, 0.0, 0.0)], 3.0, 4.0)
	assert_lt(v.x, 0.0, "should be pushed away from a neighbour on the +X side")
	assert_almost_eq(v.z, 0.0, 0.001, "a purely +X neighbour induces no Z push")


func test_push_magnitude_equals_speed() -> void:
	var v := EnemyScript.separation_velocity(Vector3.ZERO, [Vector3(1.0, 0.0, 0.0)], 3.0, 4.0)
	assert_almost_eq(v.length(), 4.0, 0.001, "a non-zero push is normalized to the given speed")


func test_symmetric_neighbours_cancel_out() -> void:
	# Equidistant neighbours on opposite sides → pushes cancel.
	var neighbours := [Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)]
	var v := EnemyScript.separation_velocity(Vector3.ZERO, neighbours, 3.0, 4.0)
	assert_almost_eq(v.length(), 0.0, 0.001, "opposite, equal pushes should cancel")


func test_ignores_vertical_separation() -> void:
	# Only horizontal distance matters; a neighbour directly overhead is "on top".
	var v := EnemyScript.separation_velocity(Vector3.ZERO, [Vector3(0.5, 5.0, 0.0)], 3.0, 4.0)
	assert_lt(v.x, 0.0, "horizontal offset should still push despite the height difference")
	assert_almost_eq(v.y, 0.0, 0.001, "separation steering stays in the horizontal plane")
