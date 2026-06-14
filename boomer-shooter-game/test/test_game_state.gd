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


# ── Mana ──────────────────────────────────────────────────────────────────────

func test_mana_initialises_at_max() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	assert_eq(gs.current_mana, gs.max_mana, "current_mana should start at max_mana")


func test_try_spend_mana_succeeds_when_sufficient() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	var before: int = gs.current_mana
	var result: bool = gs.try_spend_mana(10)
	assert_true(result, "try_spend_mana should return true when mana is sufficient")
	assert_eq(gs.current_mana, before - 10, "current_mana should decrease by cost")


func test_try_spend_mana_fails_when_insufficient() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	# drain almost all mana first
	gs.try_spend_mana(gs.max_mana - 5)
	var before: int = gs.current_mana
	var result: bool = gs.try_spend_mana(10)
	assert_false(result, "try_spend_mana should return false when mana is insufficient")
	assert_eq(gs.current_mana, before, "current_mana should not change on failed spend")


func test_try_spend_mana_exact_amount_succeeds() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	var result: bool = gs.try_spend_mana(gs.max_mana)
	assert_true(result, "spending exactly all mana should succeed")
	assert_eq(gs.current_mana, 0, "current_mana should be 0 after spending all")


func test_mana_regen_clamps_to_max() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs.try_spend_mana(20)
	# apply a large delta so regen would overshoot max
	gs._process(1000.0)
	assert_eq(gs.current_mana, gs.max_mana, "regen should not exceed max_mana")


func test_mana_regen_increases_over_time() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs.try_spend_mana(gs.max_mana)
	assert_eq(gs.current_mana, 0)
	# 1 second of regen — should have regenerated at least 1 mana
	gs._process(1.0)
	assert_gt(gs.current_mana, 0, "mana should regenerate after 1 second")


# ── Win / Lose ────────────────────────────────────────────────────────────────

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


func test_reset_restores_mana_to_max() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs.try_spend_mana(gs.max_mana)
	assert_eq(gs.current_mana, 0, "precondition: mana drained")

	gs.reset()
	assert_eq(gs.current_mana, gs.max_mana, "reset should restore current_mana to max_mana")


func test_reset_clears_regen_accumulator() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs.try_spend_mana(gs.max_mana)
	# Partial-second regen leaves a fractional remainder in the accumulator.
	gs._process(0.05)
	assert_gt(gs._mana_regen_accum, 0.0, "precondition: accumulator has a fractional remainder")

	gs.reset()
	assert_eq(gs._mana_regen_accum, 0.0, "reset should zero the regen accumulator")


func test_reset_is_idempotent() -> void:
	var gs := GameStateScript.new()
	add_child_autofree(gs)
	gs._on_level_exit_reached()

	gs.reset()
	gs.reset()
	assert_eq(gs.run_state, gs.RunState.PLAYING, "reset should be idempotent for run_state")
	assert_eq(gs.current_mana, gs.max_mana, "reset should be idempotent for mana")
