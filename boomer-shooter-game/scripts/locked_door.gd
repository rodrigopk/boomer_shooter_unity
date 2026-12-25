class_name LockedDoor
extends Area3D
## A door the player can't open, e.g. the tower door at the top of the Undercroft's
## first stair. It only explains itself: while the player stands in this area, the
## crosshair prompt reads `prompt`. Interact presses do nothing. It uses the same
## in-range pattern as objective_switch.gd, minus the interaction.

@export var prompt: String = "The door is closed."

var _player_in_range: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true
		EventBus.interaction_prompt_changed.emit(self, prompt)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		EventBus.interaction_prompt_changed.emit(self, "")


# Clear the prompt if the level unloads (death → restart) while the player is near,
# so the crosshair text never sticks.
func _exit_tree() -> void:
	if _player_in_range:
		EventBus.interaction_prompt_changed.emit(self, "")
