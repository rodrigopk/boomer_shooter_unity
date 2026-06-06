extends GutTest

const EnemyDataScript = preload("res://scripts/data/enemy_data.gd")


func test_enemy_data_has_sane_defaults() -> void:
	var enemy := EnemyDataScript.new()
	assert_eq(enemy.max_health, 0, "max_health default should be 0")
	assert_eq(enemy.move_speed, 0.0, "move_speed default should be 0.0")
	assert_eq(enemy.damage, 0, "damage default should be 0")
	assert_eq(enemy.detection_range, 0.0, "detection_range default should be 0.0")
