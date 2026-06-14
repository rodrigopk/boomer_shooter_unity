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
