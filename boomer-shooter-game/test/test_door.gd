extends GutTest

const DoorScript = preload("res://scripts/door.gd")

const LEAF_SIZE := Vector3(2.0, 3.0, 0.3)
const CLOSED_POS := Vector3(0.0, 1.5, 0.0)


# A door with a CSGBox3D leaf laid out like the level doors (2×3×0.3, centred 1.5 m up).
# swing_duration 0 makes open/close snap to their end pose so tests stay synchronous.
func _make_door(duration: float = 0.0) -> Door:
	var door: Door = DoorScript.new()
	door.follows_level_objective = false
	door.swing_duration = duration
	var mesh := CSGBox3D.new()
	mesh.size = LEAF_SIZE
	mesh.position = CLOSED_POS
	mesh.use_collision = true
	door.door_mesh = mesh
	door.add_child(mesh)
	add_child_autofree(door)
	return door


func _yaw_deg(node: Node3D) -> float:
	return rad_to_deg(node.transform.basis.get_euler().y)


func test_door_is_closed_initially() -> void:
	var door := DoorScript.new()
	add_child_autofree(door)
	assert_false(door.is_open(), "door should be closed initially")


func test_door_opens_on_open_call() -> void:
	var door := DoorScript.new()
	add_child_autofree(door)
	door.open()
	assert_true(door.is_open(), "door should be open after open()")


func test_door_opens_when_objective_activated_signal_fires() -> void:
	var door := DoorScript.new()
	add_child_autofree(door)
	EventBus.objective_activated.emit()
	assert_true(door.is_open(), "door should open when objective_activated is emitted")


func test_door_open_is_idempotent() -> void:
	var door := DoorScript.new()
	add_child_autofree(door)
	door.open()
	door.open()
	assert_true(door.is_open(), "double-open should leave door open")


func test_open_without_assigned_mesh_does_not_crash() -> void:
	var door := DoorScript.new()
	add_child_autofree(door)  # door_mesh left null
	door.open()
	assert_true(door.is_open(), "open() should succeed even when door_mesh is unassigned")


func test_independent_door_ignores_level_objective() -> void:
	var door := DoorScript.new()
	door.follows_level_objective = false
	add_child_autofree(door)
	EventBus.objective_activated.emit()
	assert_false(door.is_open())
	door.open()
	EventBus.objective_deactivated.emit()
	assert_true(door.is_open())
	door.close()
	assert_false(door.is_open())


# ── Hinge math (pure) ─────────────────────────────────────────────────────────

func test_swung_transform_at_zero_is_the_closed_transform() -> void:
	var closed := Transform3D(Basis.IDENTITY, CLOSED_POS)
	var hinge := Vector3(-1.0, 1.5, -0.15)
	var t: Transform3D = DoorScript.swung_transform(closed, hinge, 0.0)
	assert_almost_eq(t.origin, closed.origin, Vector3.ONE * 0.001)


func test_swung_transform_keeps_the_hinge_point_fixed() -> void:
	var closed := Transform3D(Basis.IDENTITY, CLOSED_POS)
	var hinge := Vector3(-1.0, 1.5, -0.15)
	var t: Transform3D = DoorScript.swung_transform(closed, hinge, deg_to_rad(90.0))
	# The hinge corner, in leaf-local space, must land on the same parent-space point.
	var hinge_local: Vector3 = closed.affine_inverse() * hinge
	assert_almost_eq(t * hinge_local, hinge, Vector3.ONE * 0.001)


# ── Swing behaviour ───────────────────────────────────────────────────────────

func test_left_hinge_inward_swing_moves_leaf_toward_negative_z() -> void:
	var door := _make_door()
	door.open()
	var mesh: Node3D = door.door_mesh
	assert_almost_eq(absf(_yaw_deg(mesh)), 90.0, 0.01, "open leaf is turned 90°")
	# Leaf now lies along −Z from the back-left corner (-1, _, -0.15), just inside
	# the doorway: centre x = -1 + 0.15, z = -0.15 - 1.0.
	assert_almost_eq(mesh.position, Vector3(-0.85, 1.5, -1.15), Vector3.ONE * 0.001)


func test_right_hinge_mirrors_the_swing() -> void:
	var door := _make_door()
	door.hinge_side = Door.HingeSide.RIGHT
	door.open()
	assert_almost_eq(door.door_mesh.position, Vector3(0.85, 1.5, -1.15), Vector3.ONE * 0.001)


func test_outward_swing_moves_leaf_toward_positive_z() -> void:
	var door := _make_door()
	door.swing_inward = false
	door.open()
	assert_almost_eq(door.door_mesh.position, Vector3(-0.85, 1.5, 1.15), Vector3.ONE * 0.001)


func test_open_keeps_the_leaf_visible_and_solid() -> void:
	var door := _make_door()
	door.open()
	var mesh: CSGBox3D = door.door_mesh as CSGBox3D
	assert_true(mesh.visible, "the swung-open leaf is still drawn")
	assert_true(mesh.use_collision, "the swung-open leaf still blocks movement and bolts")


func test_close_returns_the_leaf_to_its_closed_transform() -> void:
	var door := _make_door()
	door.open()
	door.close()
	assert_false(door.is_open())
	assert_almost_eq(door.door_mesh.position, CLOSED_POS, Vector3.ONE * 0.001)
	assert_almost_eq(_yaw_deg(door.door_mesh), 0.0, 0.01)
	assert_true((door.door_mesh as CSGBox3D).use_collision)


func test_objective_deactivation_closes_a_following_door() -> void:
	# follows_level_objective is read in _ready, so this door is built by hand.
	var fresh: Door = DoorScript.new()
	fresh.swing_duration = 0.0
	var mesh := CSGBox3D.new()
	mesh.size = LEAF_SIZE
	mesh.position = CLOSED_POS
	fresh.door_mesh = mesh
	fresh.add_child(mesh)
	add_child_autofree(fresh)
	EventBus.objective_activated.emit()
	assert_true(fresh.is_open())
	assert_almost_eq(absf(_yaw_deg(mesh)), 90.0, 0.01)
	EventBus.objective_deactivated.emit()
	assert_false(fresh.is_open())
	assert_almost_eq(mesh.position, CLOSED_POS, Vector3.ONE * 0.001)


func test_swing_animates_over_its_duration() -> void:
	var door := _make_door(0.4)
	door.open()
	assert_almost_eq(_yaw_deg(door.door_mesh), 0.0, 0.01, "swing starts from closed")
	await wait_seconds(0.15)
	var mid: float = absf(_yaw_deg(door.door_mesh))
	assert_between(mid, 1.0, 89.0, "leaf is part-way through its swing")
	await wait_seconds(0.4)
	assert_almost_eq(absf(_yaw_deg(door.door_mesh)), 90.0, 0.01, "swing settles fully open")


func test_close_mid_swing_reverses_from_the_current_angle() -> void:
	var door := _make_door(0.4)
	door.open()
	await wait_seconds(0.2)
	var reached: float = absf(_yaw_deg(door.door_mesh))
	door.close()
	await wait_physics_frames(1)
	assert_lt(absf(_yaw_deg(door.door_mesh)), reached + 0.01, "reverses without jumping open")
	assert_gt(absf(_yaw_deg(door.door_mesh)), 0.5, "reverses without snapping shut")
	await wait_seconds(0.4)
	assert_almost_eq(_yaw_deg(door.door_mesh), 0.0, 0.01)


# ── Door-opened event (drives the door sound via AudioManager) ────────────────

func test_open_emits_door_opened_once_and_close_does_not() -> void:
	var door := _make_door()
	watch_signals(EventBus)
	door.open()
	door.open()
	assert_signal_emit_count(EventBus, "door_opened", 1, "repeat opens stay silent")
	assert_signal_emitted_with_parameters(EventBus, "door_opened", [door])
	door.close()
	assert_signal_emit_count(EventBus, "door_opened", 1, "closing does not play the opening sound")
	door.open()
	assert_signal_emit_count(EventBus, "door_opened", 2, "re-opening plays it again")
