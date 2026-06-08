class_name Door
extends Node3D

var _open: bool = false


func _ready() -> void:
	EventBus.objective_activated.connect(_on_objective_activated)


func open() -> void:
	if _open:
		return
	_open = true
	# Hide and disable collision on the child CSGBox3D named "DoorMesh" (created in editor).
	var mesh := get_node_or_null("DoorMesh")
	if mesh != null:
		mesh.visible = false
		if "use_collision" in mesh:
			mesh.set("use_collision", false)
	Log.write("[Door] Opened")


func is_open() -> bool:
	return _open


func _on_objective_activated() -> void:
	open()
