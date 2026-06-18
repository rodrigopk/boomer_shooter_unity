extends GutTest

const SpellDataScript = preload("res://scripts/data/spell_data.gd")


func test_spell_data_has_sane_defaults() -> void:
	var spell := SpellDataScript.new()
	# display_name defaults to empty string — that's fine
	assert_eq(spell.damage, 0, "damage default should be 0")
	assert_eq(spell.projectile_speed, 0.0, "projectile_speed default should be 0.0")
	assert_eq(spell.cooldown, 0.0, "cooldown default should be 0.0")


func test_spell_data_color_defaults_to_white() -> void:
	# The crosshair tints its ring with the active spell's color. A white default
	# means an un-themed spell still renders a visible (neutral) ring.
	var spell := SpellDataScript.new()
	assert_eq(spell.color, Color.WHITE, "color default should be white")


func test_spell_data_defaults_to_projectile_cast() -> void:
	# Existing firebolt/lightning spells rely on PROJECTILE being the default so they
	# keep working after the cast_type field was added (ADR-0023).
	var spell := SpellDataScript.new()
	assert_eq(spell.cast_type, SpellDataScript.CastType.PROJECTILE,
		"cast_type default should be PROJECTILE")


func test_spell_data_cone_defaults() -> void:
	var spell := SpellDataScript.new()
	assert_eq(spell.cone_range, 0.0, "cone_range default should be 0.0")
	assert_eq(spell.cone_angle_deg, 0.0, "cone_angle_deg default should be 0.0")
	assert_eq(spell.cone_tick_interval, 0.5, "cone_tick_interval default should be 0.5")


func test_spell_data_no_longer_has_mana_cost() -> void:
	# Mana was removed in ADR-0023; assert the property is gone so a stray reference
	# is caught here rather than at runtime.
	var spell := SpellDataScript.new()
	assert_false("mana_cost" in spell, "mana_cost should no longer exist on SpellData")
