extends GutTest

## Tests for the spell-indicator crosshair. We assert state (the tracked spell
## color) rather than drawn pixels — pixel layout is volatile and not worth a
## fragile test (CLAUDE.md → Testing).

const CrosshairScript = preload("res://scenes/ui/crosshair.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")


func _make_crosshair() -> Control:
	var crosshair: Control = CrosshairScript.new()
	add_child_autofree(crosshair)
	return crosshair


func test_color_defaults_to_white() -> void:
	var crosshair := _make_crosshair()
	assert_eq(crosshair.current_color(), Color.WHITE, "crosshair should start white")


func test_active_spell_changed_updates_color() -> void:
	var crosshair := _make_crosshair()
	var spell := SpellDataScript.new()
	spell.color = Color.RED
	EventBus.active_spell_changed.emit(spell)
	assert_eq(crosshair.current_color(), Color.RED, "crosshair should adopt the active spell's color")


func test_null_spell_keeps_previous_color() -> void:
	var crosshair := _make_crosshair()
	var spell := SpellDataScript.new()
	spell.color = Color.BLUE
	EventBus.active_spell_changed.emit(spell)
	EventBus.active_spell_changed.emit(null)
	assert_eq(crosshair.current_color(), Color.BLUE, "a null spell should be ignored, keeping the last color")


func test_interaction_prompt_tracks_overlapping_ranges() -> void:
	var crosshair: Control = _make_crosshair()
	var label: Label = crosshair.get_node("InteractionPrompt")
	var player := Node3D.new()
	player.add_to_group("player")
	add_child_autofree(player)
	var lever := ObjectiveSwitch.new()
	add_child_autofree(lever)
	var other := Node.new()
	add_child_autofree(other)

	assert_false(label.visible)
	lever._on_body_entered(player)
	assert_true(label.visible)
	assert_eq(label.text, "Press [E] to pull")
	EventBus.interaction_prompt_changed.emit(other, "Press [E] to pick up")
	assert_eq(label.text, "Press [E] to pick up")
	EventBus.interaction_prompt_changed.emit(other, "")
	assert_true(label.visible)
	assert_eq(label.text, "Press [E] to pull")
	lever._on_body_exited(player)
	assert_false(label.visible)
