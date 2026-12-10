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

## The ember glow, tinted to the wand's spell color (ADR-0022 / wand-viewmodel-sprite.md
## for the body/ember split's origin). The never-tinted wood/char body needs no script
## reference — Sprite3D renders itself once wired with a texture, unlike weapon_view.gd's
## Control, which has to draw both layers manually in _draw().
@export var ember_sprite: Sprite3D

## Wrapper node holding both sprites, animated to hover in place. Optional so a bare
## test instance (no scene wiring) stays crash-safe.
@export var visual: Node3D

## Peak height (world units) and angular speed (radians/sec) of the hover animation.
@export var hover_amplitude: float = 0.08
@export var hover_speed: float = 1.5

var _player_in_range: bool = false
var _hover_time: float = 0.0
var _hover_phase: float = 0.0
var _rest_y: float = 0.0


func _ready() -> void:
	add_to_group(BagOfHolding.DROP_GROUP)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_tint()
	if visual != null:
		_rest_y = visual.position.y
	# Randomised so multiple dropped wands in view don't bob in lockstep.
	_hover_phase = randf() * TAU


func _process(delta: float) -> void:
	if visual == null:
		return
	_hover_time += delta * hover_speed
	visual.position.y = _rest_y + hover_offset(_hover_time, _hover_phase, hover_amplitude)


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range and event.is_action_pressed("interact"):
		pick_up()


## Hands the carried wand to the bag and removes this pickup. Public so it can be driven
## directly in tests without synthesising an input event.
func pick_up() -> void:
	EventBus.wand_pickup_requested.emit(wand)
	Log.info("DroppedWand", "Picked up %s" % (wand.display_name() if wand != null else "?"))
	queue_free()


## Pure hover offset, in world units: a sine wave shifted by phase. Static so it can be
## unit-tested without a node — same pattern as weapon_view.gd's bob_offset().
static func hover_offset(time: float, phase: float, amplitude: float) -> float:
	return sin(time + phase) * amplitude


func _tint() -> void:
	if ember_sprite != null and wand != null and wand.spell != null:
		ember_sprite.modulate = wand.spell.color


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true
		EventBus.interaction_prompt_changed.emit(self, "Press [E] to pick up")


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		EventBus.interaction_prompt_changed.emit(self, "")


func _exit_tree() -> void:
	if _player_in_range:
		EventBus.interaction_prompt_changed.emit(self, "")
