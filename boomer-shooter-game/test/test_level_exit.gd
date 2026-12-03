extends GutTest

## Tests for LevelExit (ADR-0014): it arms on the objective and only emits
## level_exit_reached when an armed exit is entered by the player. Mirrors the
## state + signal coverage of test_door.gd / test_objective_switch.gd. The body
## handler is driven directly (no physics collision needed), as in test_door.gd.

const LevelExitScript = preload("res://scripts/level_exit.gd")


func _make_exit() -> LevelExit:
	var exit := LevelExitScript.new()
	add_child_autofree(exit)
	return exit


func _player_body() -> Node3D:
	var body := Node3D.new()
	body.add_to_group("player")
	add_child_autofree(body)
	return body


func _non_player_body() -> Node3D:
	var body := Node3D.new()
	add_child_autofree(body)
	return body


# ── Arming ────────────────────────────────────────────────────────────────────

func test_exit_is_not_armed_initially() -> void:
	var exit := _make_exit()
	assert_false(exit.is_armed(), "a fresh exit should be closed/unarmed")


func test_arm_arms_the_exit() -> void:
	var exit := _make_exit()
	exit.arm()
	assert_true(exit.is_armed(), "arm() should arm the exit")


func test_arm_is_idempotent() -> void:
	var exit := _make_exit()
	exit.arm()
	exit.arm()
	assert_true(exit.is_armed(), "double-arm should leave the exit armed")


func test_objective_activated_arms_the_exit() -> void:
	var exit := _make_exit()
	EventBus.objective_activated.emit()
	assert_true(exit.is_armed(), "the exit arms when the objective is activated")


# ── Reaching the exit ──────────────────────────────────────────────────────────

func test_player_entering_armed_exit_emits_level_exit_reached() -> void:
	var exit := _make_exit()
	exit.arm()
	watch_signals(EventBus)
	exit._on_body_entered(_player_body())
	assert_signal_emitted(EventBus, "level_exit_reached",
		"an armed exit fires level_exit_reached when the player enters")


func test_player_entering_unarmed_exit_does_nothing() -> void:
	var exit := _make_exit()  # left unarmed
	watch_signals(EventBus)
	exit._on_body_entered(_player_body())
	assert_signal_not_emitted(EventBus, "level_exit_reached",
		"an unarmed exit must not fire when entered")


func test_non_player_body_does_not_trigger_armed_exit() -> void:
	var exit := _make_exit()
	exit.arm()
	watch_signals(EventBus)
	exit._on_body_entered(_non_player_body())
	assert_signal_not_emitted(EventBus, "level_exit_reached",
		"only the player should trigger the exit, not other bodies")


func test_objective_deactivation_disarms_exit_until_reactivated() -> void:
	var exit := _make_exit()
	EventBus.objective_activated.emit()
	EventBus.objective_deactivated.emit()
	assert_false(exit.is_armed())
	watch_signals(EventBus)
	exit._on_body_entered(_player_body())
	assert_signal_not_emitted(EventBus, "level_exit_reached")
	EventBus.objective_activated.emit()
	assert_true(exit.is_armed())
