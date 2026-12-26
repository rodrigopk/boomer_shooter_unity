extends Control

## Title screen — the project's boot scene (ADR-0015). Shows the cursor and waits
## for the player to start; Start loads the gameplay scene (Torch Keep). The
## human-built scene wires a Start button's `pressed` signal to `_start_game`.

const GAME_SCENE := "res://scenes/levels/undercroft.tscn"


func _ready() -> void:
	theme = preload("res://assets/ui/menu_theme.tres")
	# The level captures the mouse; the title needs it free for the Start button.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	# Allow Enter/Space to start in addition to clicking the button.
	if event.is_action_pressed("ui_accept"):
		_start_game()


## Loads the gameplay scene. Wired to the Start button's `pressed` signal and to
## the keyboard shortcut above.
func _start_game() -> void:
	if not is_inside_tree():
		return
	Log.info("TitleScreen", "Starting game")
	get_tree().change_scene_to_file(GAME_SCENE)


# Connected to the Start button's `pressed()` signal (Godot's default callback
# name). Delegates to the shared start path.
func _on_start_button_pressed() -> void:
	_start_game()
