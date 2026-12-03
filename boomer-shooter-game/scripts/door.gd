class_name Door
extends Node3D

## The door's visual/collision mesh (the CSGBox3D built in the editor). Assigned in
## the editor rather than looked up by name, so renaming the node can't silently
## break the door — see ADR-0019.
@export var door_mesh: Node3D
@export var follows_level_objective: bool = true

var _open: bool = false
var _closed_collision_enabled: bool = false


func _ready() -> void:
	if follows_level_objective:
		EventBus.objective_activated.connect(open)
		EventBus.objective_deactivated.connect(close)


func open() -> void:
	if _open:
		return
	_open = true
	# Hide and disable collision on the editor-assigned mesh.
	if door_mesh != null:
		door_mesh.visible = false
		if "use_collision" in door_mesh:
			_closed_collision_enabled = door_mesh.get("use_collision")
			door_mesh.set("use_collision", false)
	Log.info("Door", "Opened")


func close() -> void:
	if not _open:
		return
	_open = false
	if door_mesh != null:
		door_mesh.visible = true
		if "use_collision" in door_mesh:
			door_mesh.set("use_collision", _closed_collision_enabled)
	Log.info("Door", "Closed")


func is_open() -> bool:
	return _open
