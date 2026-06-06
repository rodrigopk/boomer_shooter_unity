extends GutTest

const ProjectileScript = preload("res://scenes/spells/projectile.gd")

func test_launch_sets_direction_speed_damage() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	p.launch(Vector3(1, 0, 0), 20.0, 25)
	assert_eq(p._direction, Vector3(1, 0, 0), "direction should be set")
	assert_eq(p._speed, 20.0, "speed should be set")
	assert_eq(p._damage, 25, "damage should be set")
	assert_true(p._launched, "_launched flag should be true")

func test_launch_normalizes_direction() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	p.launch(Vector3(2, 0, 0), 10.0, 5)
	# Direction should be normalized (length ~1.0)
	assert_almost_eq(p._direction.length(), 1.0, 0.001, "direction should be normalized")

func test_physics_process_advances_position() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	p.launch(Vector3(0, 0, -1), 10.0, 5)
	var start_z: float = p.global_position.z
	p._physics_process(0.1)
	# After 0.1s at speed 10 in -Z direction: should move -1.0 on Z
	assert_almost_eq(p.global_position.z, start_z - 1.0, 0.01, "projectile should advance in direction")

func test_before_launch_physics_process_does_not_move() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	var start_pos: Vector3 = p.global_position
	p._physics_process(0.1)  # Not launched yet
	assert_eq(p.global_position, start_pos, "unlaunched projectile should not move")
