extends GutTest

## Tests for DroppedWand (ADR-0023): the emitting side of the world pickup flow.
## pick_up() hands the carried wand to the bag via EventBus and removes itself; the
## bag's receiving side is covered in test_bag_of_holding.gd. _tint must be a safe
## no-op when its optional ember_sprite/wand are unset.

const DroppedWandScript = preload("res://scenes/items/dropped_wand.gd")
const BagScript = preload("res://scenes/player/bag_of_holding.gd")
const WandScript = preload("res://scripts/data/wand.gd")
const WandQualityScript = preload("res://scripts/data/wand_quality.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")

const Q = WandQualityScript.Quality


func after_each() -> void:
	for d in get_tree().get_nodes_in_group(BagScript.DROP_GROUP):
		if is_instance_valid(d):
			d.free()


func _spell() -> SpellData:
	var s := SpellDataScript.new()
	s.display_name = "Firebolt"
	s.damage = 20
	return s


func _make_dropped(wand: Wand) -> DroppedWand:
	var dw := DroppedWandScript.new()
	dw.wand = wand
	add_child_autofree(dw)
	return dw


func test_joins_drop_group_on_ready() -> void:
	var dw := _make_dropped(WandScript.make(_spell(), Q.REGULAR, 30))
	assert_true(dw.is_in_group(BagScript.DROP_GROUP),
		"a dropped wand registers in the DROP_GROUP so the bag can cap/evict it")


func test_pick_up_requests_equip_and_frees_itself() -> void:
	var wand := WandScript.make(_spell(), Q.SUPERIOR, 50)
	var dw := _make_dropped(wand)
	watch_signals(EventBus)
	dw.pick_up()
	assert_signal_emitted(EventBus, "wand_pickup_requested",
		"pick_up broadcasts a wand for the bag to equip")
	var params: Array = get_signal_parameters(EventBus, "wand_pickup_requested")
	assert_eq(params[0], wand, "pick_up broadcasts the carried wand")
	assert_true(dw.is_queued_for_deletion(),
		"the pickup removes itself from the world after being taken")


func test_tint_is_safe_without_a_sprite() -> void:
	# ember_sprite left null (no billboard wired); _ready calls _tint() — must not crash.
	var dw := _make_dropped(WandScript.make(_spell(), Q.REGULAR, 30))
	assert_true(dw.is_inside_tree(), "a dropped wand with no sprite initialises cleanly")


func test_tint_is_safe_without_a_wand() -> void:
	# Both wand and ember_sprite unset — the most degenerate case still must not crash.
	var dw := _make_dropped(null)
	assert_true(dw.is_inside_tree(), "a dropped wand with no wand initialises cleanly")


func test_hover_offset_zero_at_time_and_phase_zero() -> void:
	assert_almost_eq(DroppedWandScript.hover_offset(0.0, 0.0, 0.08), 0.0, 0.001,
		"the hover sits at rest height when time and phase are both zero")


func test_hover_offset_peaks_at_quarter_cycle() -> void:
	var offset: float = DroppedWandScript.hover_offset(PI / 2.0, 0.0, 0.08)
	assert_almost_eq(offset, 0.08, 0.001,
		"a quarter cycle in, the hover reaches full amplitude above rest")


func test_hover_offset_phase_shift_matches_an_equal_time_advance() -> void:
	# Phase and time both feed the same sine argument, so shifting one is equivalent to
	# advancing the other by the same amount — this is what lets each dropped wand start
	# at a random phase without needing a different formula.
	var shifted: float = DroppedWandScript.hover_offset(0.0, PI / 2.0, 0.08)
	var advanced: float = DroppedWandScript.hover_offset(PI / 2.0, 0.0, 0.08)
	assert_almost_eq(shifted, advanced, 0.001,
		"phase and time are interchangeable in the sine argument")


func test_process_is_safe_without_a_visual_node() -> void:
	# visual left null (no wrapper node wired); _process must not crash.
	var dw := _make_dropped(WandScript.make(_spell(), Q.REGULAR, 30))
	dw._process(0.016)
	assert_true(dw.is_inside_tree(), "a dropped wand with no visual node keeps ticking safely")
