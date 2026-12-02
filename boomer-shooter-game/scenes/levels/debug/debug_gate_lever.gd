extends ObjectiveSwitch
## Opens the first debug gate without broadcasting the final objective.

@export var gate: Door


func activate() -> void:
	if is_activated() or gate == null:
		return
	_activated = true
	gate.open()
