extends GutTest

## Tests for SpellBook (ADR-0034): spell selection and awarding experience.

var _player: Node3D
var _book: SpellBook
var _caster: SpellCaster


func before_each() -> void:
	_player = Node3D.new()
	_caster = SpellCaster.new()
	_player.add_child(_caster)
	_book = SpellBook.new()
	_book.caster = _caster
	for spell_name: String in ["Fire", "Ice", "Thunder"]:
		var spell := SpellData.new()
		spell.display_name = spell_name
		_book.spells.append(spell)
	_player.add_child(_book)
	add_child_autofree(_player)
	await get_tree().process_frame  # the first spell is selected a frame after _ready
	watch_signals(EventBus)


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_book._unhandled_input(event)


func test_starts_with_the_first_spell_at_level_one() -> void:
	assert_eq(_book.active().spell, _book.spells[0])
	assert_eq(_book.active().level(), 1)
	assert_eq(_caster.active_progress(), _book.active(), "the caster is armed")


func test_number_actions_select_each_spell() -> void:
	for i: int in [1, 2, 0]:
		_press("select_spell_%d" % (i + 1))
		assert_eq(_book.active().spell, _book.spells[i])
		assert_eq(_caster.active_progress(), _book.active())
		assert_signal_emitted_with_parameters(EventBus, "active_spell_changed", [_book.spells[i]])


func test_selecting_the_active_spell_again_does_nothing() -> void:
	_book.select(0)
	assert_signal_not_emitted(EventBus, "active_spell_changed")


func test_selecting_a_missing_slot_does_nothing() -> void:
	_book.select(3)
	_book.select(-1)
	assert_eq(_book.active().spell, _book.spells[0])


func test_damage_earns_its_own_amount_and_a_kill_earns_double() -> void:
	EventBus.spell_damage_dealt.emit(_book.spells[0], _player, 22, false)
	assert_eq(_book.active().xp, 22)
	EventBus.spell_damage_dealt.emit(_book.spells[0], _player, 22, true)
	assert_eq(_book.active().xp, 66)


func test_experience_goes_to_the_spell_that_hit_after_switching() -> void:
	_book.select(1)
	EventBus.spell_damage_dealt.emit(_book.spells[0], _player, 30, false)
	assert_eq(_book.active().xp, 0)
	_book.select(0)
	assert_eq(_book.active().xp, 30)


func test_enemy_casts_of_the_same_spell_earn_nothing() -> void:
	var enemy := Node3D.new()
	add_child_autofree(enemy)
	EventBus.spell_damage_dealt.emit(_book.spells[0], enemy, 50, true)
	EventBus.spell_damage_dealt.emit(_book.spells[0], null, 50, true)
	assert_eq(_book.active().xp, 0)


func test_progress_and_level_ups_are_announced() -> void:
	EventBus.spell_damage_dealt.emit(_book.spells[0], _player, 50, false)
	assert_signal_emitted_with_parameters(EventBus, "spell_progress_changed", [_book.spells[0], 1, 0.5])
	assert_signal_not_emitted(EventBus, "spell_leveled_up")
	EventBus.spell_damage_dealt.emit(_book.spells[0], _player, 50, false)
	assert_signal_emitted_with_parameters(EventBus, "spell_leveled_up", [_book.spells[0], 2])


func test_player_scene_has_fire_ice_and_lightning_on_one_two_three() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	var book: SpellBook = player.get_node("SpellBook")
	var names: Array = book.spells.map(func(s: SpellData) -> String: return s.display_name)
	assert_eq(names, ["Firebolt", "Ice Cone", "Lightning"])
	player.free()
	for i: int in range(3):
		var key := InputEventKey.new()
		key.physical_keycode = (KEY_1 + i) as Key
		assert_true(InputMap.event_is_action(key, "select_spell_%d" % (i + 1)))
	assert_false(InputMap.has_action("draw_wand"))
