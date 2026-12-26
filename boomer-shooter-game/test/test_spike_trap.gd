extends GutTest

## Tests for the floor spikes' motion and dangerous moments (ADR-0035).

const DATA_PATH := "res://resources/traps/floor_spikes.tres"


func _make_spikes() -> SpikeTrap:
	var trap := SpikeTrap.new()
	trap.data = load(DATA_PATH) as TrapData
	trap.spikes = Node3D.new()
	trap.add_child(trap.spikes)
	trap.hazard = Area3D.new()
	trap.hazard.collision_layer = 0
	trap.hazard.collision_mask = 6
	trap.hazard.add_child(_box(Vector3(2.0, 0.6, 2.0), 0.3))
	trap.add_child(trap.hazard)
	add_child_autofree(trap)
	return trap


func _box(size: Vector3, y: float) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	collision.position.y = y
	return collision


func _make_victim() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = 2
	body.add_child(_box(Vector3(0.8, 1.8, 0.8), 0.9))
	var health := Health.new()
	health.name = "Health"
	body.add_child(health)
	add_child_autofree(body)
	return body


func test_extension_over_a_cycle() -> void:
	var expected: Dictionary[float, float] = {
		0.0: 0.0, 0.15: 1.0, 0.75: 1.0, 0.925: 0.5, 1.1: 0.0, 1.9: 0.0}
	for time: float in expected:
		assert_almost_eq(SpikeTrap.extension(time), expected[time], 0.001)


func test_only_dangerous_while_rising_or_up() -> void:
	var expected: Dictionary[float, int] = {0.1: 65, 0.5: 65, 0.9: 100, 1.5: 100}
	for time: float in expected:
		var trap := _make_spikes()
		trap.set_physics_process(false)
		var body := _make_victim()
		trap.trigger()
		trap.advance(time)
		trap.strike(body)
		assert_eq(Health.of(body).current_health, expected[time], "at %s s" % time)


func test_idle_spikes_leave_only_tips_showing() -> void:
	var trap := _make_spikes()
	assert_almost_eq(trap.spikes.position.y, -0.55, 0.001)


func test_standing_still_is_hit() -> void:
	var body := _make_victim()
	var trap := _make_spikes()
	await wait_physics_frames(5)
	assert_eq(Health.of(body).current_health, 100, "idle spikes are harmless")
	trap.trigger()
	await wait_physics_frames(24)
	assert_eq(Health.of(body).current_health, 65)


func test_data_values() -> void:
	var data := load(DATA_PATH) as TrapData
	assert_eq(data.damage, 35)
	assert_eq(data.cycle_duration, 2.0)
	assert_eq(data.active_duration, 30.0)
	assert_eq(data.rearm_duration, 90.0)
