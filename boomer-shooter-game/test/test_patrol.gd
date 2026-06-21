extends GutTest

## Tests for the pure patrol-axis selection used at spawn (ADR-0024).
## Enemy.compute_patrol_endpoints is static and takes measured ray distances, so it
## is testable without a physics world — mirroring the tangential_velocity /
## in_cone convention (ADR-0021). The raycasting itself and the pacing/dwell glue
## are integration-tested by manual playtest.

const EnemyScript = preload("res://scenes/enemies/enemy.gd")

const X := Vector3(1.0, 0.0, 0.0)
const Z := Vector3(0.0, 0.0, 1.0)


func _axis(dir: Vector3, plus: float, minus: float) -> Dictionary:
	return {"dir": dir, "plus": plus, "minus": minus}


func test_picks_the_longest_axis() -> void:
	# X axis spans 4m total, Z axis spans 16m — Z should win.
	var candidates := [_axis(X, 2.0, 2.0), _axis(Z, 8.0, 8.0)]
	var route := EnemyScript.compute_patrol_endpoints(Vector3.ZERO, candidates, 20.0, 1.0)
	assert_true(route["valid"], "a 16m axis should be a valid patrol route")
	# Endpoints lie along Z (the chosen axis), not X.
	assert_almost_eq(route["a"].x, 0.0, 0.001, "endpoints should run along the chosen Z axis")
	assert_almost_eq(route["b"].x, 0.0, 0.001, "endpoints should run along the chosen Z axis")


func test_applies_wall_margin() -> void:
	# 8m clear each way, 1m margin → endpoints sit 7m out, not 8m.
	var candidates := [_axis(Z, 8.0, 8.0)]
	var route := EnemyScript.compute_patrol_endpoints(Vector3.ZERO, candidates, 100.0, 1.0)
	assert_almost_eq(route["a"].z, 7.0, 0.001, "the +Z endpoint should be pulled in by the margin")
	assert_almost_eq(route["b"].z, -7.0, 0.001, "the -Z endpoint should be pulled in by the margin")


func test_caps_total_length_at_max() -> void:
	# 50m clear each way but max_len 10 → each half capped at 5m.
	var candidates := [_axis(Z, 50.0, 50.0)]
	var route := EnemyScript.compute_patrol_endpoints(Vector3.ZERO, candidates, 10.0, 1.0)
	assert_almost_eq(route["a"].z, 5.0, 0.001, "each half should be capped at max_len / 2")
	assert_almost_eq(route["b"].z, -5.0, 0.001, "each half should be capped at max_len / 2")


func test_short_axis_is_not_a_valid_route() -> void:
	# Boxed in: under MIN_PATROL_LENGTH of usable space after the margin.
	var candidates := [_axis(X, 1.0, 1.0), _axis(Z, 1.2, 1.0)]
	var route := EnemyScript.compute_patrol_endpoints(Vector3.ZERO, candidates, 20.0, 1.0)
	assert_false(route["valid"], "a cramped spot should not yield a patrol route")


func test_endpoints_offset_from_spawn() -> void:
	# Endpoints are relative to the spawn position, not the origin.
	var spawn := Vector3(10.0, 0.0, -4.0)
	var candidates := [_axis(Z, 6.0, 6.0)]
	var route := EnemyScript.compute_patrol_endpoints(spawn, candidates, 100.0, 1.0)
	assert_almost_eq(route["a"].z, 1.0, 0.001, "the +Z endpoint should be spawn.z + 5")
	assert_almost_eq(route["b"].z, -9.0, 0.001, "the -Z endpoint should be spawn.z - 5")
	assert_almost_eq(route["a"].x, 10.0, 0.001, "endpoints keep the spawn's other coordinates")
