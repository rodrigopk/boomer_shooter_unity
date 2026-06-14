extends GutTest

## TitleScreen starts the game on the confirm action. The actual scene swap is
## guarded by is_inside_tree() (integration concern); here we verify the input
## routes to the start handler.

const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")


func _make_title() -> Object:
	var t: Object = partial_double(TitleScreenScript).new()
	autofree(t)
	t._ready()
	return t


func _accept_event() -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = "ui_accept"
	ev.pressed = true
	return ev


func test_confirm_action_starts_game() -> void:
	var t: Object = _make_title()
	t._unhandled_input(_accept_event())
	assert_called(t, "_start_game")


func test_start_button_callback_starts_game() -> void:
	var t: Object = _make_title()
	t._on_start_button_pressed()
	assert_called(t, "_start_game")


func test_other_input_does_not_start_game() -> void:
	var t: Object = _make_title()
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	t._unhandled_input(ev)
	assert_not_called(t, "_start_game")
