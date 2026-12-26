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


func test_projectile_color_defaults_white() -> void:
	# Tint for the enemy's billboard projectile (parallels SpellData.color). White
	# default means an un-tinted projectile shows its glow texture as-is.
	var enemy := EnemyDataScript.new()
	assert_eq(enemy.projectile_color, Color.WHITE, "projectile_color default should be white")


func test_tactical_ai_fields_have_sane_defaults() -> void:
	# New tuning for smarter AI (ADR-0021). Defaults of 0 mean an un-tuned enemy
	# degrades gracefully (no strafing / no fleeing) rather than misbehaving.
	var enemy := EnemyDataScript.new()
	assert_eq(enemy.strafe_distance, 0.0, "strafe_distance default should be 0.0")
	assert_eq(enemy.strafe_speed, 0.0, "strafe_speed default should be 0.0")
	assert_eq(enemy.orbit_flip_interval, 0.0, "orbit_flip_interval default should be 0.0")
	assert_eq(enemy.flee_speed, 0.0, "flee_speed default should be 0.0")
	assert_eq(enemy.flee_dwell_time, 0.0, "flee_dwell_time default should be 0.0")


func test_small_potion_drop_thresholds() -> void:
	for kind: String in ["melee_chaser", "goblin_archer"]:
		var data: EnemyData = load("res://resources/enemies/%s.tres" % kind)
		assert_true(data.drops_small_potion(0.249), kind)
		assert_false(data.drops_small_potion(0.25), kind)
	var caster: EnemyData = load("res://resources/enemies/ranged_caster.tres")
	assert_false(caster.drops_small_potion(0.0))
	assert_false(EnemyData.new().drops_small_potion(0.0))
