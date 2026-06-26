class_name BagOfHolding
extends Node

## The player's "infinite bag of holding" (ADR-0023). Owns the single held wand and the
## 30s draw cooldown, and drives the whole wand lifecycle: drawing a random wand (R),
## dropping the outgoing wand into the world when it still has charges, discarding spent
## wands, and equipping a picked-up wand without touching the cooldown.
##
## It pushes the active wand into the SpellCaster via set_wand() and broadcasts state on
## EventBus (held_wand_changed / wand_charges_changed / bag_cooldown_changed) so the HUD
## and viewmodel stay decoupled (ADR-0002).

## Spells a drawn wand can roll. Assign firebolt / lightning / ice_cone in the editor.
@export var spell_pool: Array[SpellData] = []
## Seconds the bag is unavailable after a draw.
@export var draw_cooldown: float = 30.0
## Scene instanced when a charged wand is dropped on the map. Built in the editor.
@export var dropped_wand_scene: PackedScene
## Hard cap on dropped wands; the oldest is evicted (FIFO) past this.
@export var max_dropped: int = 20
## The player's SpellCaster, fed the active wand. Assign in the editor.
@export var caster: SpellCaster

const DROP_GROUP: StringName = &"dropped_wands"

var _wand: Wand = null
var _cooldown_remaining: float = 0.0
# Monotonic stamp written onto each dropped wand so the FIFO eviction knows which is
# oldest without relying on group ordering.
var _drop_seq: int = 0


func _ready() -> void:
	EventBus.wand_pickup_requested.connect(_on_pickup_requested)
	# Start holding a random wand with the bag ready (ADR-0023). Deferred so HUD
	# listeners are connected before this first broadcast (mirrors SpellCaster).
	_initialize_starting_wand.call_deferred()


func _initialize_starting_wand() -> void:
	_wand = Wand.random(spell_pool)
	if caster != null:
		caster.set_wand(_wand)
	_broadcast_wand()
	EventBus.bag_cooldown_changed.emit(0.0, draw_cooldown)  # ready


func _process(delta: float) -> void:
	if _cooldown_remaining <= 0.0:
		return
	_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
	EventBus.bag_cooldown_changed.emit(_cooldown_remaining, draw_cooldown)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("draw_wand"):
		draw_from_bag()


func current_wand() -> Wand:
	return _wand


func is_ready() -> bool:
	return _cooldown_remaining <= 0.0


## Draws a fresh random wand from the bag, subject to the cooldown. Returns false (and
## does nothing) when the bag is still on cooldown or has no spell pool.
func draw_from_bag() -> bool:
	if not is_ready():
		Log.debug("BagOfHolding", "Bag on cooldown (%.1fs) — cannot draw" % _cooldown_remaining)
		return false
	if spell_pool.is_empty():
		Log.info("BagOfHolding", "Empty spell pool — cannot draw")
		return false
	_replace_current(Wand.random(spell_pool))
	_cooldown_remaining = draw_cooldown
	EventBus.bag_cooldown_changed.emit(_cooldown_remaining, draw_cooldown)
	Log.info("BagOfHolding", "Drew %s — cooldown %.0fs" % [_wand.display_name(), draw_cooldown])
	return true


## Equips a wand picked up from the map. Unlike draw_from_bag(), this does NOT start or
## extend the draw cooldown (ADR-0023).
func pick_up(wand: Wand) -> void:
	_replace_current(wand)
	Log.info("BagOfHolding", "Picked up %s" % (_wand.display_name() if _wand != null else "nothing"))


## True when an outgoing wand should be dropped on the map rather than destroyed: it
## exists and still has charges. Spent wands are discarded. Pure — unit-testable.
static func should_drop(wand: Wand) -> bool:
	return wand != null and not wand.is_spent()


func _replace_current(new_wand: Wand) -> void:
	if should_drop(_wand):
		_drop_wand(_wand)
	_wand = new_wand
	if caster != null:
		caster.set_wand(_wand)
	_broadcast_wand()


func _broadcast_wand() -> void:
	EventBus.held_wand_changed.emit(_wand)
	if _wand != null:
		EventBus.wand_charges_changed.emit(_wand.charges)


func _drop_wand(wand: Wand) -> void:
	if dropped_wand_scene == null:
		Log.warn("BagOfHolding", "No dropped_wand_scene — wand discarded instead of dropped")
		return
	var dropped: DroppedWand = dropped_wand_scene.instantiate() as DroppedWand
	if dropped == null:
		Log.warn("BagOfHolding", "dropped_wand_scene is not a DroppedWand — discarded")
		return
	dropped.wand = wand
	_drop_seq += 1
	dropped.drop_order = _drop_seq

	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_tree().root
	scene_root.add_child(dropped)
	# Place it at the player's feet (the bag is a child of the player).
	var host := get_parent()
	if host is Node3D:
		dropped.global_position = (host as Node3D).global_position
	_enforce_drop_cap()


## Frees the oldest dropped wand(s) until the map is back within max_dropped.
func _enforce_drop_cap() -> void:
	var drops: Array = get_tree().get_nodes_in_group(DROP_GROUP)
	while drops.size() > max_dropped:
		var oldest: DroppedWand = null
		for d in drops:
			if oldest == null or d.drop_order < oldest.drop_order:
				oldest = d
		if oldest == null:
			break
		drops.erase(oldest)
		oldest.free()  # immediate so the count is correct if we loop again
		Log.info("BagOfHolding", "Dropped-wand cap reached — evicted oldest")


func _on_pickup_requested(wand: Wand) -> void:
	pick_up(wand)
