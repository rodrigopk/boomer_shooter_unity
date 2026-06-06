extends GutTest

const HealthScript = preload("res://scripts/components/health.gd")
const GameStateScript = preload("res://scripts/autoload/game_state.gd")


func test_game_state_updates_on_health_change() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)

	var gs := GameStateScript.new()
	add_child_autofree(gs)

	gs.connect_to_player_health(health)
	assert_eq(gs.max_health, 100, "max_health should match Health.max_health")
	assert_eq(gs.current_health, 100, "current_health should match Health.current_health")

	health.take_damage(30)
	assert_eq(gs.current_health, 70, "current_health should update on health_changed")


func test_game_state_tracks_max_health() -> void:
	var health := HealthScript.new()
	health.max_health = 200
	add_child_autofree(health)

	var gs := GameStateScript.new()
	add_child_autofree(gs)

	gs.connect_to_player_health(health)
	assert_eq(gs.max_health, 200, "max_health should be 200")
