extends GutTest

const DoorScript = preload("res://scripts/door.gd")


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


# ── door_mesh @export wiring (ADR-0019) ───────────────────────────────────────

func test_open_hides_assigned_door_mesh() -> void:
	var door := DoorScript.new()
	var mesh := Node3D.new()
	door.door_mesh = mesh
	door.add_child(mesh)
	add_child_autofree(door)
	door.open()
	assert_false(mesh.visible, "opening the door should hide the assigned door_mesh")


func test_open_without_assigned_mesh_does_not_crash() -> void:
	var door := DoorScript.new()
	add_child_autofree(door)  # door_mesh left null
	door.open()
	assert_true(door.is_open(), "open() should succeed even when door_mesh is unassigned")


func test_objective_deactivation_restores_door_mesh_and_collision() -> void:
	var door := DoorScript.new()
	var mesh := CSGBox3D.new()
	mesh.use_collision = true
	door.door_mesh = mesh
	door.add_child(mesh)
	add_child_autofree(door)
	EventBus.objective_activated.emit()
	assert_false(mesh.visible)
	assert_false(mesh.use_collision)
	EventBus.objective_deactivated.emit()
	assert_false(door.is_open())
	assert_true(mesh.visible)
	assert_true(mesh.use_collision)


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
