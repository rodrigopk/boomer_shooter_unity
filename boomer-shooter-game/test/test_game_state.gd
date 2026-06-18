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


# ── Win / Lose ────────────────────────────────────────────────────────────────
# Mana was removed in ADR-0023 (charges on wands replace the global pool), so the
# mana-spend/regen tests that used to live here are gone.

func test_initial_run_state_is_playing() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	assert_eq(gs.run_state, gs.RunState.PLAYING, "initial run_state should be PLAYING")


func test_player_death_sets_lost_state() -> void:
	var health := HealthScript.new()
	health.max_health = 10
	add_child_autofree(health)

	var gs := GameStateScript.new()
	add_child_autofree(gs)

	gs.connect_to_player_health(health)
	health.take_damage(10)
	assert_eq(gs.run_state, gs.RunState.LOST, "run_state should be LOST after player dies")


func test_level_exit_reached_sets_won_state() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs._on_level_exit_reached()
	assert_eq(gs.run_state, gs.RunState.WON, "run_state should be WON after level exit reached")


func test_won_state_does_not_change_on_repeated_exit() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs._on_level_exit_reached()
	gs._on_level_exit_reached()
	assert_eq(gs.run_state, gs.RunState.WON, "WON state should be idempotent")


# ── Reset (Week 4) ──────────────────────────────────────────────────────────────

func test_reset_returns_run_state_to_playing() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs._on_level_exit_reached()
	assert_eq(gs.run_state, gs.RunState.WON, "precondition: run_state is WON")

	gs.reset()
	assert_eq(gs.run_state, gs.RunState.PLAYING, "reset should return run_state to PLAYING")


func test_reset_is_idempotent() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs._on_level_exit_reached()

	gs.reset()
	gs.reset()
	assert_eq(gs.run_state, gs.RunState.PLAYING, "reset should be idempotent for run_state")
