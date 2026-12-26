extends GutTest

## Tests for the swinging blade's motion and hit rate (ADR-0035).

const DATA_PATH := "res://resources/traps/swinging_blade.tres"


func _make_blade() -> SwingingBlade:
	var trap := SwingingBlade.new()
	trap.data = load(DATA_PATH) as TrapData
	trap.pivot = Node3D.new()
	trap.add_child(trap.pivot)
	add_child_autofree(trap)
	trap.set_physics_process(false)
	return trap


func test_swing_starts_and_ends_at_rest() -> void:
	var expected: Dictionary[float, float] = {0.0: 1.0, 0.75: 0.0, 1.5: -1.0, 2.25: 0.0, 3.0: 1.0}
	for time: float in expected:
		assert_almost_eq(SwingingBlade.swing_angle(time, 3.0, 1.0), expected[time], 0.001)


func test_hits_twice_per_cycle() -> void:
	var trap := _make_blade()
	var body := CharacterBody3D.new()
	var health := Health.new()
	health.name = "Health"
	body.add_child(health)
	add_child_autofree(body)
	trap.trigger()
	trap.advance(0.75)
	trap.strike(body)
	trap.strike(body)
	assert_eq(health.current_health, 55)
	trap.advance(1.5)
	trap.strike(body)
	assert_eq(health.current_health, 10)


func test_ready_pose_is_at_rest() -> void:
	assert_almost_eq(_make_blade().pivot.rotation.z, deg_to_rad(45.0), 0.001)


func test_data_values() -> void:
	var data := load(DATA_PATH) as TrapData
	assert_eq(data.damage, 45)
	assert_eq(data.cycle_duration, 3.0)
	assert_eq(data.active_duration, 30.0)
	assert_eq(data.rearm_duration, 90.0)


func test_blade_and_hazard_deploy_from_the_slot_and_retract_only_on_final_pass() -> void:
	for angle: float in [45.0, -45.0]:
		var blade := preload("res://scenes/traps/swinging_blade.tscn").instantiate() as SwingingBlade
		blade.swing_angle_deg = angle
		blade.position.y = 4.0
		add_child_autofree(blade)
		blade.set_physics_process(false)
		assert_false(blade.pivot.visible)
		assert_gt(blade.hazard.global_position.y, 4.0)
		blade.trigger()
		blade.advance(0.25)
		assert_true(blade.pivot.visible)
		assert_between(blade.hazard.global_position.y, 1.5, 3.99)
		assert_eq(signf(blade.hazard.global_position.x), signf(angle))
		blade.advance(0.5)
		assert_almost_eq(blade.hazard.global_position, Vector3(0, 0.3, 0), Vector3.ONE * 0.001)
		blade.advance(2.25)
		assert_true(blade.pivot.visible)
		assert_lt(blade.hazard.global_position.y, 2.0)
		blade.advance(Trap.active_time(blade.data) - 3.25)
		assert_between(blade.hazard.global_position.y, 1.5, 3.99)
		blade.advance(0.25)
		assert_eq(blade.get_phase(), Trap.Phase.REARMING)
		assert_false(blade.pivot.visible)
		assert_gt(blade.hazard.global_position.y, 4.0)
		blade.advance(blade.data.rearm_duration)
		assert_false(blade.pivot.visible)
