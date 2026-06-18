extends GutTest

## Tests for BagOfHolding (ADR-0023): starting wand, draw cooldown gating, drop-on-switch,
## spent-wand discard, FIFO drop cap, and cooldown-free pickup.

const BagScript = preload("res://scenes/player/bag_of_holding.gd")
const DroppedWandScript = preload("res://scenes/items/dropped_wand.gd")
const WandScript = preload("res://scripts/data/wand.gd")
const WandQualityScript = preload("res://scripts/data/wand_quality.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")

const Q = WandQualityScript.Quality


func after_each() -> void:
	for d in get_tree().get_nodes_in_group(BagScript.DROP_GROUP):
		d.free()


func _spell() -> SpellData:
	var s := SpellDataScript.new()
	s.display_name = "Firebolt"
	s.damage = 20
	return s


func _drop_scene() -> PackedScene:
	# Pack a bare DroppedWand so the bag can instantiate drops without a committed .tscn.
	var dw := DroppedWandScript.new()
	var ps := PackedScene.new()
	ps.pack(dw)
	dw.free()
	return ps


func _make_bag(with_drop_scene: bool = false) -> BagOfHolding:
	var bag := BagScript.new()
	bag.spell_pool = [_spell()] as Array[SpellData]
	if with_drop_scene:
		bag.dropped_wand_scene = _drop_scene()
	add_child_autofree(bag)
	return bag


# ── Starting state ────────────────────────────────────────────────────────────

func test_starts_with_a_wand_and_ready_bag() -> void:
	var bag := _make_bag()
	await get_tree().process_frame  # deferred starting-wand init
	assert_not_null(bag.current_wand(), "player starts holding a wand")
	assert_true(bag.is_ready(), "the bag is ready to draw at the start")


# ── Drawing ───────────────────────────────────────────────────────────────────

func test_draw_starts_cooldown() -> void:
	var bag := _make_bag()
	await get_tree().process_frame
	watch_signals(EventBus)
	var ok: bool = bag.draw_from_bag()
	assert_true(ok, "a draw succeeds while the bag is ready")
	assert_false(bag.is_ready(), "the draw starts the cooldown")
	assert_signal_emitted(EventBus, "held_wand_changed", "the new wand is broadcast")
	assert_signal_emitted(EventBus, "bag_cooldown_changed", "cooldown progress is broadcast")


func test_draw_blocked_while_on_cooldown() -> void:
	var bag := _make_bag()
	await get_tree().process_frame
	bag.draw_from_bag()
	var held: Wand = bag.current_wand()
	var ok: bool = bag.draw_from_bag()
	assert_false(ok, "a second draw during cooldown fails")
	assert_eq(bag.current_wand(), held, "the held wand is unchanged")


# ── Pickup (cooldown-free) ──────────────────────────────────────────────────────

func test_pickup_equips_without_touching_cooldown() -> void:
	var bag := _make_bag()
	await get_tree().process_frame
	bag.draw_from_bag()  # start the cooldown
	assert_false(bag.is_ready(), "precondition: on cooldown")
	var picked := WandScript.make(_spell(), Q.SUPERIOR, 50)
	bag.pick_up(picked)
	assert_eq(bag.current_wand(), picked, "pickup equips the wand")
	assert_false(bag.is_ready(), "pickup must not clear the draw cooldown")


func test_pickup_via_event_bus_request() -> void:
	var bag := _make_bag()
	await get_tree().process_frame
	var picked := WandScript.make(_spell(), Q.REGULAR, 25)
	EventBus.wand_pickup_requested.emit(picked)
	assert_eq(bag.current_wand(), picked, "the bag equips a wand requested via EventBus")


# ── Dropping ────────────────────────────────────────────────────────────────────

func test_should_drop_only_charged_wands() -> void:
	assert_true(BagScript.should_drop(WandScript.make(_spell(), Q.REGULAR, 5)),
		"a charged wand is dropped")
	assert_false(BagScript.should_drop(WandScript.make(_spell(), Q.REGULAR, 0)),
		"a spent wand is discarded, not dropped")
	assert_false(BagScript.should_drop(null), "no wand → nothing to drop")


func test_switching_drops_the_charged_wand() -> void:
	var bag := _make_bag(true)
	await get_tree().process_frame  # starting wand has 20–50 charges (droppable)
	var before: int = get_tree().get_nodes_in_group(BagScript.DROP_GROUP).size()
	bag.pick_up(WandScript.make(_spell(), Q.REGULAR, 30))
	var after: int = get_tree().get_nodes_in_group(BagScript.DROP_GROUP).size()
	assert_eq(after, before + 1, "switching away from a charged wand drops it on the map")


func test_spent_wand_is_not_dropped() -> void:
	var bag := _make_bag(true)
	await get_tree().process_frame
	# Force the held wand to spent, then switch — nothing should be dropped.
	bag.current_wand().charges = 0
	var before: int = get_tree().get_nodes_in_group(BagScript.DROP_GROUP).size()
	bag.pick_up(WandScript.make(_spell(), Q.REGULAR, 30))
	var after: int = get_tree().get_nodes_in_group(BagScript.DROP_GROUP).size()
	assert_eq(after, before, "a spent wand is destroyed, not dropped")


func test_fifo_eviction_caps_dropped_wands() -> void:
	var bag := _make_bag(true)
	bag.max_dropped = 3
	await get_tree().process_frame
	# Each pickup of a charged wand drops the previously held charged wand.
	for i in 6:
		bag.pick_up(WandScript.make(_spell(), Q.REGULAR, 30))
	var drops: Array = get_tree().get_nodes_in_group(BagScript.DROP_GROUP)
	assert_eq(drops.size(), 3, "the map never exceeds max_dropped wands")
	var min_order: int = 1 << 30
	for d in drops:
		min_order = mini(min_order, d.drop_order)
	assert_gt(min_order, 1, "the oldest dropped wands were evicted first (FIFO)")
