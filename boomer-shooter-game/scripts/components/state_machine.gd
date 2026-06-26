class_name StateMachine
extends Node

## A small, reusable finite-state machine (ADR-0021). Holds named State children
## and dispatches per-frame updates to the current one. Host-agnostic — it knows
## nothing about enemies; concrete states carry any actor-specific logic.

## Emitted on every transition (including start, where from_name is "").
signal state_changed(from_name: String, to_name: String)

## The currently active state, or null before start().
var current: State
## The name the current state was registered under.
var current_name: String = ""

var _states: Dictionary = {}


## Registers a state under a name and adds it as a child so it lives in the tree.
func add_state(state_name: String, state: State) -> void:
	state.machine = self
	_states[state_name] = state
	add_child(state)


## Enters the initial state. Unlike transition_to, there is no prior state to exit.
func start(state_name: String) -> void:
	if not _states.has(state_name):
		Log.warn("StateMachine", "start(%s): unknown state — ignored" % state_name)
		return
	current = _states[state_name]
	current_name = state_name
	current.enter()
	state_changed.emit("", state_name)


## Exits the current state and enters the named one. Unknown targets are ignored.
func transition_to(state_name: String) -> void:
	if not _states.has(state_name):
		Log.warn("StateMachine", "transition_to(%s): unknown state — ignored" % state_name)
		return
	var from_name: String = current_name
	if current != null:
		current.exit()
	current = _states[state_name]
	current_name = state_name
	current.enter()
	state_changed.emit(from_name, state_name)


## Dispatches the physics tick to the current state (no-op before start()).
func physics_update(delta: float) -> void:
	if current != null:
		current.physics_update(delta)
