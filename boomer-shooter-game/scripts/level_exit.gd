class_name LevelExit
extends Area3D

## Armed by the Door when the objective is completed.
## Only emits level_exit_reached when the player enters and this is armed.
var _armed: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	EventBus.objective_activated.connect(_on_objective_activated)


func arm() -> void:
	_armed = true
	Log.info("LevelExit", "Armed — exit is now open")


func is_armed() -> bool:
	return _armed


func _on_objective_activated() -> void:
	arm()


func _on_body_entered(body: Node3D) -> void:
	if not _armed:
		return
	if body.is_in_group("player"):
		Log.info("LevelExit", "Player reached exit")
		EventBus.level_exit_reached.emit()
