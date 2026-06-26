class_name Door
extends Node3D

## The door's visual/collision mesh (the CSGBox3D built in the editor). Assigned in
## the editor rather than looked up by name, so renaming the node can't silently
## break the door — see ADR-0019.
@export var door_mesh: Node3D

var _open: bool = false


func _ready() -> void:
	EventBus.objective_activated.connect(_on_objective_activated)


func open() -> void:
	if _open:
		return
	_open = true
	# Hide and disable collision on the editor-assigned mesh.
	if door_mesh != null:
		door_mesh.visible = false
		if "use_collision" in door_mesh:
			door_mesh.set("use_collision", false)
	Log.info("Door", "Opened")


func is_open() -> bool:
	return _open


func _on_objective_activated() -> void:
	open()
