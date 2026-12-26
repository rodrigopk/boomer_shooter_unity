extends Control

const GAME_SCENE := "res://scenes/levels/undercroft.tscn"
const Menu := preload("res://scenes/ui/menu.gd")


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var menu := Menu.new()
	menu.start_requested.connect(_start_game)
	menu.exit_requested.connect(get_tree().quit)
	add_child(menu)


func _start_game() -> void:
	Log.info("TitleScreen", "Starting game")
	get_tree().change_scene_to_file(GAME_SCENE)
