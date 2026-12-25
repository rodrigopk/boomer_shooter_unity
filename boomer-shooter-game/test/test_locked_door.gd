extends GutTest

## LockedDoor is a prompt-only area: it shows "The door is closed." while the player
## stands near it and clears the prompt when they leave or the level unloads.

const LockedDoorScript = preload("res://scripts/locked_door.gd")
const SIGNAL := "interaction_prompt_changed"


func _make_door() -> Area3D:
	var door: Area3D = LockedDoorScript.new()
	add_child_autofree(door)
	return door


func _make_player() -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.add_to_group("player")
	add_child_autofree(player)
	return player


func _last_prompt() -> String:
	var params: Array = get_signal_parameters(EventBus, SIGNAL)
	return params[1] if params != null and params.size() > 1 else "<none>"


func test_player_entering_shows_closed_prompt() -> void:
	var door := _make_door()
	watch_signals(EventBus)
	door._on_body_entered(_make_player())
	assert_signal_emitted_with_parameters(EventBus, SIGNAL, [door, "The door is closed."])


func test_player_leaving_clears_prompt() -> void:
	var door := _make_door()
	var player := _make_player()
	watch_signals(EventBus)
	door._on_body_entered(player)
	door._on_body_exited(player)
	assert_signal_emit_count(EventBus, SIGNAL, 2)
	assert_eq(_last_prompt(), "", "leaving the door clears the prompt")


func test_non_player_body_shows_nothing() -> void:
	var door := _make_door()
	var crate := StaticBody3D.new()
	add_child_autofree(crate)
	watch_signals(EventBus)
	door._on_body_entered(crate)
	door._on_body_exited(crate)
	assert_signal_emit_count(EventBus, SIGNAL, 0)


func test_freeing_while_in_range_clears_prompt() -> void:
	var door: Area3D = LockedDoorScript.new()
	add_child(door)
	watch_signals(EventBus)
	door._on_body_entered(_make_player())
	door.free()
	assert_signal_emit_count(EventBus, SIGNAL, 2)
	assert_eq(_last_prompt(), "", "unloading the level mid-prompt clears it")
