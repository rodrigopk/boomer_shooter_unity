extends GutTest

## Tests for the pressure plate's links to its traps (ADR-0035).


func _make_trap(rearm: float = 1.0) -> Trap:
	var trap := Trap.new()
	trap.data = TrapData.new()
	trap.data.damage = 1
	trap.data.active_duration = 0.1
	trap.data.rearm_duration = rearm
	trap.data.cycle_duration = 0.1
	add_child_autofree(trap)
	trap.set_physics_process(false)
	return trap


func _make_plate(traps: Array[Trap]) -> PressurePlate:
	var plate := PressurePlate.new()
	plate.traps = traps
	plate.plate_mesh = Node3D.new()
	plate.plate_mesh.position.y = 0.04
	plate.add_child(plate.plate_mesh)
	plate.trigger_area = Area3D.new()
	plate.trigger_area.collision_layer = 0
	plate.trigger_area.collision_mask = 6
	plate.trigger_area.add_child(_box(Vector3(1.0, 0.15, 1.0), 0.075))
	plate.add_child(plate.trigger_area)
	add_child_autofree(plate)
	return plate


func _box(size: Vector3, y: float) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	collision.position.y = y
	return collision


func _make_body(layer: int, with_health: bool = true) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = layer
	body.position = Vector3(20.0, 0.0, 0.0)
	body.add_child(_box(Vector3(0.8, 1.8, 0.8), 0.9))
	if with_health:
		var health := Health.new()
		health.name = "Health"
		body.add_child(health)
	add_child_autofree(body)
	return body


func test_press_fires_every_linked_trap() -> void:
	var traps: Array[Trap] = [_make_trap(), _make_trap()]
	var plate := _make_plate(traps)
	assert_false(plate.is_sunk())
	plate.press(_make_body(2))
	assert_eq(traps[0].get_phase(), Trap.Phase.ACTIVE)
	assert_eq(traps[1].get_phase(), Trap.Phase.ACTIVE)
	assert_true(plate.is_sunk())
	assert_almost_eq(plate.plate_mesh.position.y, -0.03, 0.001)


func test_press_while_sunk_does_nothing() -> void:
	var fast := _make_trap(1.0)
	var slow := _make_trap(5.0)
	var plate := _make_plate([fast, slow])
	var body := _make_body(2)
	plate.press(body)
	fast.advance(2.0)
	slow.advance(2.0)
	assert_true(fast.is_ready())
	plate.press(body)
	assert_true(fast.is_ready(), "a sunk plate must not fire the trap that is already ready")
	assert_eq(slow.get_phase(), Trap.Phase.REARMING)


func test_rises_only_when_all_traps_are_ready() -> void:
	var fast := _make_trap(1.0)
	var slow := _make_trap(5.0)
	var plate := _make_plate([fast, slow])
	plate.press(_make_body(2))
	fast.advance(2.0)
	slow.advance(2.0)
	assert_true(plate.is_sunk())
	slow.advance(4.0)
	assert_false(plate.is_sunk())
	assert_almost_eq(plate.plate_mesh.position.y, 0.04, 0.001)


func test_enemy_and_player_trigger_it() -> void:
	for layer: int in [2, 4]:
		var trap := _make_trap()
		_make_plate([trap])
		var body := _make_body(layer)
		await wait_physics_frames(3)
		body.position = Vector3.ZERO
		await wait_physics_frames(4)
		assert_eq(trap.get_phase(), Trap.Phase.ACTIVE, "layer %d" % layer)
		body.position = Vector3(20.0, 0.0, 0.0)
		await wait_physics_frames(3)


func test_body_without_health_does_not() -> void:
	var trap := _make_trap()
	_make_plate([trap]).press(_make_body(2, false))
	assert_true(trap.is_ready())


func test_plates_sharing_a_trap_agree() -> void:
	var trap := _make_trap()
	var first := _make_plate([trap])
	var second := _make_plate([trap])
	first.press(_make_body(2))
	assert_true(second.is_sunk())
	assert_almost_eq(second.plate_mesh.position.y, -0.03, 0.001)
	trap.advance(2.0)
	assert_false(first.is_sunk())
	assert_false(second.is_sunk())


func test_standing_on_rising_plate_does_not_refire() -> void:
	var trap := _make_trap()
	_make_plate([trap])
	var body := _make_body(2)
	await wait_physics_frames(3)
	body.position = Vector3.ZERO
	await wait_physics_frames(4)
	assert_eq(trap.get_phase(), Trap.Phase.ACTIVE)
	trap.advance(2.0)
	await wait_physics_frames(4)
	assert_true(trap.is_ready(), "standing still must not fire the plate again")
	body.position = Vector3(20.0, 0.0, 0.0)
	await wait_physics_frames(4)
	body.position = Vector3.ZERO
	await wait_physics_frames(4)
	assert_eq(trap.get_phase(), Trap.Phase.ACTIVE, "stepping off and on fires it")


func test_empty_or_null_links_are_safe() -> void:
	var body := _make_body(2)
	for traps: Array[Trap] in [[] as Array[Trap], [null] as Array[Trap]]:
		var plate := _make_plate(traps)
		plate.press(body)
		assert_false(plate.is_sunk())
