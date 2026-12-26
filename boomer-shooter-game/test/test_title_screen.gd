extends GutTest

const TITLE := preload("res://scenes/ui/title_screen.tscn")
const OVERLAY := preload("res://scenes/ui/game_over_overlay.tscn")

var _mouse_mode: Input.MouseMode


func before_each() -> void:
	_mouse_mode = Input.mouse_mode


func after_each() -> void:
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	get_viewport().push_input(event)
	event.pressed = false
	get_viewport().push_input(event)


func test_title_controls_returns_focus_to_controls() -> void:
	add_child_autofree(TITLE.instantiate())
	var start := get_viewport().gui_get_focus_owner() as Button
	assert_eq(start.text, "Start game")
	_press(KEY_DOWN)
	var controls := get_viewport().gui_get_focus_owner() as Button
	assert_eq(controls.text, "Controls")
	_press(KEY_ENTER)
	assert_false(controls.is_visible_in_tree())
	_press(KEY_ESCAPE)
	assert_true(controls.has_focus())
	assert_false(get_tree().paused)


func test_escape_backs_out_of_controls_before_resuming() -> void:
	add_child_autofree(OVERLAY.instantiate())
	_press(KEY_ESCAPE)
	assert_true(get_tree().paused)
	if not get_tree().paused:
		return
	var controls := get_viewport().gui_get_focus_owner() as Button
	assert_eq(controls.text, "Controls")
	_press(KEY_ENTER)
	assert_false(controls.is_visible_in_tree())
	_press(KEY_ESCAPE)
	assert_true(get_tree().paused)
	assert_true(controls.has_focus())
	_press(KEY_ESCAPE)
	assert_false(get_tree().paused)
	assert_false(controls.is_visible_in_tree())


func test_exit_requests_quit_without_starting_game() -> void:
	var menu := preload("res://scenes/ui/menu.gd").new()
	add_child_autofree(menu)
	watch_signals(menu)
	_press(KEY_DOWN)
	_press(KEY_DOWN)
	_press(KEY_ENTER)
	assert_signal_emitted(menu, "exit_requested")
	assert_signal_not_emitted(menu, "start_requested")
