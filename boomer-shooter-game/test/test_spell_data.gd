extends GutTest

const SpellDataScript = preload("res://scripts/data/spell_data.gd")


func test_spell_data_has_sane_defaults() -> void:
	var spell := SpellDataScript.new()
	# display_name defaults to empty string — that's fine
	assert_eq(spell.mana_cost, 0, "mana_cost default should be 0")
	assert_eq(spell.damage, 0, "damage default should be 0")
	assert_eq(spell.projectile_speed, 0.0, "projectile_speed default should be 0.0")
	assert_eq(spell.cooldown, 0.0, "cooldown default should be 0.0")
