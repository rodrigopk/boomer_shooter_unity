extends GutTest

const ObjectiveSwitchScript = preload("res://scripts/objective_switch.gd")


func test_switch_is_not_activated_initially() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	assert_false(sw.is_activated(), "switch should not be activated initially")


func test_activate_sets_activated() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	sw.activate()
	assert_true(sw.is_activated(), "switch should be activated after activate()")


func test_activate_is_idempotent() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	sw.activate()
	sw.activate()
	assert_true(sw.is_activated(), "double-activate should leave switch activated")


func test_activate_emits_objective_activated_signal() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	watch_signals(EventBus)
	sw.activate()
	assert_signal_emitted(EventBus, "objective_activated")


func test_second_activate_does_not_emit_again() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	sw.activate()
	watch_signals(EventBus)
	sw.activate()
	assert_signal_not_emitted(EventBus, "objective_activated",
		"second activate should not re-emit signal")
