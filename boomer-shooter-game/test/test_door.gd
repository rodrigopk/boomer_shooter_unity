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
