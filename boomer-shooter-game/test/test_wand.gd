extends GutTest

const WandScript = preload("res://scripts/data/wand.gd")
const WandQualityScript = preload("res://scripts/data/wand_quality.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")

const Q = WandQualityScript.Quality


func _spell(name: String, damage: int) -> SpellData:
	var spell := SpellDataScript.new()
	spell.display_name = name
	spell.damage = damage
	return spell


func test_effective_damage_scales_with_quality() -> void:
	var spell := _spell("Firebolt", 20)
	assert_eq(WandScript.make(spell, Q.REGULAR, 30).effective_damage(), 20,
		"Regular deals baseline damage")
	assert_eq(WandScript.make(spell, Q.SUPERIOR, 50).effective_damage(), 30,
		"Superior deals 1.5x (20 → 30)")
	assert_eq(WandScript.make(spell, Q.DEFECTIVE, 25).effective_damage(), 12,
		"Defective deals 0.6x (20 → 12)")


func test_is_spent() -> void:
	var spell := _spell("Firebolt", 20)
	assert_true(WandScript.make(spell, Q.REGULAR, 0).is_spent(), "0 charges is spent")
	assert_false(WandScript.make(spell, Q.REGULAR, 1).is_spent(), "1 charge is not spent")


func test_display_name_includes_quality_suffix() -> void:
	var spell := _spell("Firebolt", 20)
	assert_eq(WandScript.make(spell, Q.REGULAR, 30).display_name(), "Firebolt",
		"Regular shows the plain spell name")
	assert_eq(WandScript.make(spell, Q.SUPERIOR, 50).display_name(), "Firebolt — Superior",
		"Superior is suffixed")
	assert_eq(WandScript.make(spell, Q.DEFECTIVE, 25).display_name(), "Firebolt — Defective",
		"Defective is suffixed")


func test_accuracy_drift_delegates_to_quality() -> void:
	var spell := _spell("Firebolt", 20)
	assert_eq(WandScript.make(spell, Q.REGULAR, 30).accuracy_drift(), 0.0,
		"Regular wand has no drift")
	assert_gt(WandScript.make(spell, Q.DEFECTIVE, 30).accuracy_drift(), 0.0,
		"Defective wand drifts")


func test_random_draws_from_pool() -> void:
	var spell := _spell("Firebolt", 20)
	var pool: Array[SpellData] = [spell]
	var wand: Wand = WandScript.random(pool)
	assert_not_null(wand, "random() returns a wand for a non-empty pool")
	assert_eq(wand.spell, spell, "drawn spell comes from the pool")
	assert_between(wand.charges, 20, 50, "drawn charges within the global range")
	assert_true(wand.quality in [Q.REGULAR, Q.SUPERIOR, Q.DEFECTIVE], "valid quality")


func test_random_returns_null_for_empty_pool() -> void:
	var empty: Array[SpellData] = []
	assert_null(WandScript.random(empty), "random() returns null for an empty pool")
