extends ObjectiveSwitch
## A lever that opens/closes its own gate (a Door) without broadcasting the level
## objective — e.g. Torch Keep's inner gate. Same interaction and gargoyle animation as
## the ObjectiveSwitch it extends.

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
