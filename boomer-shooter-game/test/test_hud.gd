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


func _make_hud() -> CanvasLayer:
	var hud: CanvasLayer = load("res://scenes/ui/HUD.tscn").instantiate()
	add_child_autofree(hud)
	return hud


func test_hud_shows_active_spell_name_level_and_progress() -> void:
	var hud := _make_hud()
	var spell := SpellDataScript.new()
	spell.display_name = "Firebolt"
	EventBus.active_spell_changed.emit(spell)
	EventBus.spell_progress_changed.emit(spell, 3, 0.4)
	assert_eq(hud.get_node("Control/SpellNameLabel").text, "Firebolt")
	assert_eq(hud.get_node("Control/SpellLevelLabel").text, "Lv 3")
	assert_almost_eq(hud.get_node("Control/SpellXpBar").value, 40.0, 0.001)


func test_hud_ignores_progress_of_a_spell_that_is_not_active() -> void:
	var hud := _make_hud()
	var active := SpellDataScript.new()
	EventBus.active_spell_changed.emit(active)
	EventBus.spell_progress_changed.emit(active, 2, 0.5)
	EventBus.spell_progress_changed.emit(SpellDataScript.new(), 4, 0.9)
	assert_eq(hud.get_node("Control/SpellLevelLabel").text, "Lv 2")


func test_portrait_reacts_to_health_changes_and_returns_to_neutral() -> void:
	var hud: CanvasLayer = load("res://scenes/ui/HUD.tscn").instantiate()
	add_child_autofree(hud)
	var face: Sprite2D = hud.get_node_or_null("Control/Portrait")
	assert_not_null(face)
	if face == null:
		return
	assert_eq(face.frame, 0)
	hud._on_health_changed(100, 100)
	hud._on_health_changed(75, 100)
	assert_eq(face.frame_coords, Vector2i(1, 1))
	await wait_seconds(0.15)
	assert_eq(face.frame_coords, Vector2i(2, 1))
	hud._on_health_changed(75, 100)
	assert_eq(face.frame_coords, Vector2i(2, 1))
	hud._on_health_changed(100, 100)
	assert_eq(face.frame, 3)
	await wait_seconds(0.2)
	assert_eq(face.frame, 4)
	await wait_seconds(0.7)
	assert_eq(face.frame, 0)


func test_portrait_damage_thresholds_and_healing() -> void:
	var hud: CanvasLayer = load("res://scenes/ui/HUD.tscn").instantiate()
	add_child_autofree(hud)
	var face: Sprite2D = hud.get_node("Control/Portrait")
	var thresholds := {150: 0, 121: 0, 120: 1, 91: 1, 90: 2, 61: 2, 60: 3, 31: 3, 30: 4, 0: 4}
	for hp: int in thresholds:
		hud._on_health_changed(hp, 150)
		assert_eq(face.frame_coords.y, thresholds[hp], "%d/150 HP" % hp)
	hud._on_health_changed(61, 150)
	assert_eq(face.frame_coords, Vector2i(3, 2))
	await wait_seconds(0.7)
	assert_eq(face.frame_coords, Vector2i(0, 2))
