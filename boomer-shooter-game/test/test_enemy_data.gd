extends GutTest

const EnemyDataScript = preload("res://scripts/data/enemy_data.gd")


func test_enemy_data_has_sane_defaults() -> void:
	var enemy := EnemyDataScript.new()
	assert_eq(enemy.max_health, 0, "max_health default should be 0")
	assert_eq(enemy.move_speed, 0.0, "move_speed default should be 0.0")
	assert_eq(enemy.damage, 0, "damage default should be 0")
	assert_eq(enemy.detection_range, 0.0, "detection_range default should be 0.0")


func test_ranged_fields_have_sane_defaults() -> void:
	var enemy := EnemyDataScript.new()
	assert_eq(enemy.attack_range, 0.0, "attack_range default should be 0.0")
	assert_eq(enemy.preferred_distance, 0.0, "preferred_distance default should be 0.0")
	assert_eq(enemy.attack_cooldown, 0.0, "attack_cooldown default should be 0.0")
	assert_eq(enemy.projectile_speed, 0.0, "projectile_speed default should be 0.0")


func test_attack_projectile_defaults_null() -> void:
	var enemy := EnemyDataScript.new()
	assert_null(enemy.attack_projectile, "attack_projectile should default to null")
