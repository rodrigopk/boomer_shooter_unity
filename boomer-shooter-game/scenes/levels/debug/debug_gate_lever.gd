extends ObjectiveSwitch
## Opens the first debug gate without broadcasting the final objective.

@export var gate: Door


func activate() -> void:
	if is_activated() or gate == null:
		return
	_set_activated(true)
	gate.open()


func deactivate() -> void:
	if not is_activated() or gate == null:
		return
	_set_activated(false)
	gate.close()
