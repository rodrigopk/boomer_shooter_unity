class_name DroppedWand
extends Area3D

## A wand lying on the map, dropped when the player switched away from a still-charged
## wand (ADR-0023). Picked up with the interact action (E) while the player stands on it,
## reusing the in-range/interact pattern from objective_switch.gd. On pickup it asks the
## bag to equip its wand (via EventBus, so it stays decoupled) and frees itself.

## The wand this pickup carries (spell + quality + charges). Set by the bag when dropped.
var wand: Wand = null
## FIFO stamp set by the bag; lower = older. Used for the dropped-wand cap eviction.
var drop_order: int = 0

## Optional billboard halves, wired in the scene. body_sprite is the wand shaft +
## charred tip (drawn in full colour, never tinted); ember_sprite is the greyscale
## glow inside the tip, tinted to the wand's spell color — same split as the
## first-person viewmodel (ADR-0022 / wand-viewmodel-sprite.md).
@export var body_sprite: Sprite3D
@export var ember_sprite: Sprite3D

var _player_in_range: bool = false


func _ready() -> void:
	add_to_group(BagOfHolding.DROP_GROUP)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_tint()


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range and event.is_action_pressed("interact"):
		pick_up()


## Hands the carried wand to the bag and removes this pickup. Public so it can be driven
## directly in tests without synthesising an input event.
func pick_up() -> void:
	EventBus.wand_pickup_requested.emit(wand)
	Log.info("DroppedWand", "Picked up %s" % (wand.display_name() if wand != null else "?"))
	queue_free()


func _tint() -> void:
	if ember_sprite != null and wand != null and wand.spell != null:
		ember_sprite.modulate = wand.spell.color


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
