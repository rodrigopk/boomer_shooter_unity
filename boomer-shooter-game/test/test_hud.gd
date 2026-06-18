extends GutTest

## Tests for the HUD's pure helpers — spell-icon resolution and the numeric
## readout formatting. Layout is volatile and not worth a fragile test
## (CLAUDE.md → Testing).

const HudScript = preload("res://scenes/ui/hud.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")


func test_format_readout_shows_current_over_max() -> void:
	assert_eq(HudScript.format_readout(76, 100), "76/100", "readout should be current/max")


func test_format_readout_handles_full_and_empty() -> void:
	assert_eq(HudScript.format_readout(0, 100), "0/100", "empty stat reads 0/max")
	assert_eq(HudScript.format_readout(100, 100), "100/100", "full stat reads max/max")


func test_icon_for_prefers_assigned_icon() -> void:
	var spell := SpellDataScript.new()
	var art := PlaceholderTexture2D.new()
	spell.icon = art
	assert_eq(HudScript.icon_for(spell), art, "an assigned icon should be used as-is")


func test_icon_for_falls_back_to_color_swatch() -> void:
	# No art assigned: the HUD should still show something — a swatch in the
	# spell's color (the same color the crosshair ring uses).
	var spell := SpellDataScript.new()
	spell.color = Color.RED
	var tex: Texture2D = HudScript.icon_for(spell)
	assert_not_null(tex, "a spell without an icon should still resolve to a visible swatch")
