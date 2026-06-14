extends GutTest

## Tests for the generic, host-agnostic StateMachine + State components (ADR-0021).
## A SpyState records enter/exit/physics calls so we can assert dispatch without
## any enemy or physics world.

const StateMachineScript = preload("res://scripts/components/state_machine.gd")
const StateScript = preload("res://scripts/components/state.gd")


class SpyState:
	extends "res://scripts/components/state.gd"
	var enter_count: int = 0
	var exit_count: int = 0
	var physics_count: int = 0
	var last_delta: float = -1.0

	func enter() -> void:
		enter_count += 1

	func exit() -> void:
		exit_count += 1

	func physics_update(delta: float) -> void:
		physics_count += 1
		last_delta = delta


func _make_machine() -> StateMachine:
	var machine: StateMachine = StateMachineScript.new()
	add_child_autofree(machine)
	return machine


func test_start_enters_initial_state() -> void:
	var machine := _make_machine()
	var a := SpyState.new()
	machine.add_state("a", a)
	machine.start("a")
	assert_eq(machine.current, a, "current should be the started state")
	assert_eq(a.enter_count, 1, "start should call enter() once on the initial state")


func test_add_state_sets_back_reference() -> void:
	var machine := _make_machine()
	var a := SpyState.new()
	machine.add_state("a", a)
	assert_eq(a.machine, machine, "add_state should set the state's machine back-reference")


func test_transition_calls_exit_then_enter() -> void:
	var machine := _make_machine()
	var a := SpyState.new()
	var b := SpyState.new()
	machine.add_state("a", a)
	machine.add_state("b", b)
	machine.start("a")
	machine.transition_to("b")
	assert_eq(a.exit_count, 1, "leaving state a should call its exit()")
	assert_eq(b.enter_count, 1, "entering state b should call its enter()")
	assert_eq(machine.current, b, "current should be b after transition")


func test_physics_update_dispatches_to_current_only() -> void:
	var machine := _make_machine()
	var a := SpyState.new()
	var b := SpyState.new()
	machine.add_state("a", a)
	machine.add_state("b", b)
	machine.start("a")
	machine.physics_update(0.25)
	assert_eq(a.physics_count, 1, "physics_update should dispatch to the current state")
	assert_almost_eq(a.last_delta, 0.25, 0.0001, "delta should pass through unchanged")
	assert_eq(b.physics_count, 0, "non-current states should not receive physics_update")


func test_state_changed_emitted_on_transition() -> void:
	var machine := _make_machine()
	machine.add_state("a", SpyState.new())
	machine.add_state("b", SpyState.new())
	machine.start("a")
	watch_signals(machine)
	machine.transition_to("b")
	assert_signal_emitted(machine, "state_changed", "transition should emit state_changed")


func test_transition_to_unknown_state_is_ignored() -> void:
	var machine := _make_machine()
	var a := SpyState.new()
	machine.add_state("a", a)
	machine.start("a")
	machine.transition_to("nonexistent")
	assert_eq(machine.current, a, "an unknown target should leave current unchanged")
	assert_eq(a.exit_count, 0, "an unknown target should not exit the current state")
