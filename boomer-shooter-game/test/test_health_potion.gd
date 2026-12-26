extends GutTest

const POTION := preload("res://scenes/items/health_potion.tscn")

var player: CharacterBody3D
var hp: Health
var potion: Area3D


func before_each() -> void:
	player = CharacterBody3D.new()
	player.add_to_group("player")
	hp = Health.new()
	hp.name = "Health"
	hp.max_health = 150
	player.add_child(hp)
	add_child_autofree(player)
	potion = POTION.instantiate()
	add_child_autofree(potion)
	watch_signals(EventBus)


func test_small_rounds_and_only_heals_once() -> void:
	hp.take_damage(120)
	potion.body_entered.emit(player)
	potion.body_entered.emit(player)
	assert_eq(hp.current_health, 68)
	assert_signal_emit_count(EventBus, "potion_consumed", 1)
	assert_true(potion.is_queued_for_deletion())


func test_medium_heals_half_max() -> void:
	potion.set("medium", true)
	hp.take_damage(120)
	potion.body_entered.emit(player)
	assert_eq(hp.current_health, 105)
	assert_signal_emit_count(EventBus, "potion_consumed", 1)
	assert_true(potion.is_queued_for_deletion())


func test_full_health_saves_vial_for_later() -> void:
	potion.body_entered.emit(player)
	assert_signal_not_emitted(EventBus, "potion_consumed")
	assert_false(potion.is_queued_for_deletion())
	hp.take_damage(1)
	potion.body_entered.emit(player)
	assert_eq(hp.current_health, 150)
	assert_true(potion.is_queued_for_deletion())


func test_ignores_enemies_and_dead_players() -> void:
	player.remove_from_group("player")
	hp.take_damage(100)
	potion.body_entered.emit(player)
	assert_eq(hp.current_health, 50)
	assert_false(potion.is_queued_for_deletion())
	player.add_to_group("player")
	hp.take_damage(50)
	potion.body_entered.emit(player)
	assert_false(potion.is_queued_for_deletion())


func _forced_drop_enemy(room: Node3D) -> Enemy:
	var enemy := preload("res://scenes/enemies/enemy.tscn").instantiate() as Enemy
	enemy.data = enemy.data.duplicate()
	enemy.data.small_potion_chance = 1.0
	enemy.position = Vector3.UP
	room.add_child(enemy)
	return enemy


func test_lethal_hit_leaves_one_small_vial_at_floor_height() -> void:
	var room := Node3D.new()
	room.position = Vector3(8, 3, 4)
	add_child_autofree(room)
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.position.y = -0.5
	floor_body.add_child(collision)
	room.add_child(floor_body)
	await get_tree().physics_frame
	var enemy := _forced_drop_enemy(room)
	var health := Health.of(enemy)
	health.take_damage(1)
	assert_eq(room.find_children("*", "Area3D", false, false).size(), 0)
	health.take_damage(100)
	health.take_damage(100)
	await get_tree().process_frame
	var drops := room.find_children("*", "Area3D", false, false)
	assert_eq(drops.size(), 1)
	if drops.size() == 1:
		var drop := drops[0] as Area3D
		assert_false(drop.get("medium"))
		assert_almost_eq(drop.global_position, room.global_position, Vector3.ONE * 0.001)


func test_no_floating_vial_over_a_pit() -> void:
	var room := Node3D.new()
	add_child_autofree(room)
	Health.of(_forced_drop_enemy(room)).take_damage(100)
	await get_tree().process_frame
	assert_eq(room.find_children("*", "Area3D", false, false).size(), 0)
