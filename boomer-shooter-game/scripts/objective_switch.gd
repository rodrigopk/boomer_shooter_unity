class_name ObjectiveSwitch
extends Area3D

@export var chain_sprite: AnimatedSprite3D

var _activated: bool = false
var _player_in_range: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or not event.is_action_pressed("interact"):
		return
	if chain_sprite != null and chain_sprite.is_playing():
		return
	if _activated:
		deactivate()
	else:
		activate()


func activate() -> void:
	if _activated:
		return
	_set_activated(true)
	Log.info("ObjectiveSwitch", "Activated")
	EventBus.objective_activated.emit()


func deactivate() -> void:
	if not _activated:
		return
	_set_activated(false)
	Log.info("ObjectiveSwitch", "Deactivated")
	EventBus.objective_deactivated.emit()


func _set_activated(active: bool) -> void:
	_activated = active
	if active:
		EventBus.chain_pulled.emit()
	if chain_sprite != null:
		chain_sprite.play(&"pull_down" if active else &"retract")


func is_activated() -> bool:
	return _activated


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true
		EventBus.interaction_prompt_changed.emit(self, "Press [E] to pull")


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		EventBus.interaction_prompt_changed.emit(self, "")


func _exit_tree() -> void:
	if _player_in_range:
		EventBus.interaction_prompt_changed.emit(self, "")
