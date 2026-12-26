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
