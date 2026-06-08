class_name ObjectiveSwitch
extends Area3D

var _activated: bool = false
var _player_in_range: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range and event.is_action_pressed("interact"):
		activate()


func activate() -> void:
	if _activated:
		return
	_activated = true
	Log.write("[ObjectiveSwitch] Activated")
	EventBus.objective_activated.emit()


func is_activated() -> bool:
	return _activated


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
