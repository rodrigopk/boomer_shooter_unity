extends Node
## Owns the game window's display mode (fullscreen vs windowed).
##
## Release builds launch fullscreen; debug builds (including editor Play runs)
## stay windowed at the project's initial window size (1280×720) so developers
## can keep the editor and terminal alongside the game.
##
## A future settings menu should call set_fullscreen() to toggle the mode at
## runtime; persistence to disk (ConfigFile) will be added at that point.


func _ready() -> void:
	# OS.is_debug_build() returns true in the Godot editor and in debug exports,
	# and false only in a release export — so developers always get a windowed view.
	if not OS.is_debug_build():
		set_fullscreen(true)


## Switch the game window between fullscreen and windowed mode.
## Called automatically at startup for release builds; exposed for a future
## settings menu to call at runtime.
func set_fullscreen(enabled: bool) -> void:
	var mode: DisplayServer.WindowMode = (
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	DisplayServer.window_set_mode(mode)
