extends GutTest

## Tests for Enemy behaviour: melee path (unchanged) and ranged path (new).
## Enemy requires CharacterBody3D in a physics world, so these tests focus on
## the data-driven branch decisions rather than full physics simulation.

const EnemyDataScript = preload("res://scripts/data/enemy_data.gd")

var _data_melee: EnemyData
var _data_ranged: EnemyData


func before_each() -> void:
	_data_melee = EnemyDataScript.new()
	_data_melee.display_name = "Melee Chaser"
	_data_melee.max_health = 50
	_data_melee.move_speed = 3.0
	_data_melee.damage = 10
	_data_melee.detection_range = 15.0
	# attack_projectile intentionally left null — melee path

	_data_ranged = EnemyDataScript.new()
	_data_ranged.display_name = "Ranged Caster"
	_data_ranged.max_health = 30
	_data_ranged.move_speed = 2.0
	_data_ranged.damage = 15
	_data_ranged.detection_range = 20.0
	_data_ranged.attack_range = 12.0
	_data_ranged.preferred_distance = 8.0
	_data_ranged.attack_cooldown = 2.0
	_data_ranged.projectile_speed = 15.0
	# attack_projectile: leave null to test the guard without needing a real scene


func test_melee_enemy_is_melee_when_no_projectile() -> void:
	assert_null(_data_melee.attack_projectile, "melee data should have null attack_projectile")


func test_ranged_enemy_has_attack_range() -> void:
	assert_gt(_data_ranged.attack_range, 0.0, "ranged data should have a positive attack_range")


func test_ranged_enemy_has_preferred_distance() -> void:
	assert_gt(_data_ranged.preferred_distance, 0.0, "ranged data should have a positive preferred_distance")


func test_ranged_enemy_has_attack_cooldown() -> void:
	assert_gt(_data_ranged.attack_cooldown, 0.0, "ranged data should have a positive attack_cooldown")


func test_is_ranged_contract() -> void:
	# The enemy script branches on data.is_ranged() (ADR-0023): ranged if it has a
	# spell OR the legacy attack_projectile. Melee enemies have neither.
	assert_false(_data_melee.is_ranged(), "no spell and no projectile => melee path")

	# Assigning a spell alone makes an enemy ranged (the new path).
	var spell := preload("res://scripts/data/spell_data.gd").new()
	_data_ranged.spell = spell
	assert_true(_data_ranged.is_ranged(), "a spell makes the enemy a ranged caster")


func test_legacy_projectile_still_reads_as_ranged() -> void:
	# Backwards compatibility: an enemy with only the old attack_projectile field set
	# is still treated as ranged.
	var legacy := EnemyDataScript.new()
	legacy.attack_projectile = preload("res://scenes/spells/projectile.tscn")
	assert_true(legacy.is_ranged(), "legacy attack_projectile still reads as ranged")
