extends Node
## Owns the game window's display mode (fullscreen vs windowed).
##
## Release builds launch fullscreen; debug builds (including editor Play runs)
## maximize the window so the OS fills the available screen space — this avoids
## hardcoding pixel sizes that break on HiDPI/Retina displays.
##
## A future settings menu should call set_fullscreen() to toggle the mode at
## runtime; persistence to disk (ConfigFile) will be added at that point.


func _ready() -> void:
	# OS.is_debug_build() returns true in the Godot editor and in debug exports,
	# and false only in a release export.
	if OS.is_debug_build():
		# Maximize rather than hardcode a pixel size: on HiDPI/Retina displays
		# fixed pixel values are interpreted in physical pixels, making the window
		# appear at half the expected logical size. Maximized lets the OS fill the
		# available screen space correctly regardless of display scale.
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		Log.info("DisplayManager", "debug build — window maximized")
	else:
		set_fullscreen(true)
		Log.info("DisplayManager", "release build — fullscreen")


## Switch the game window between fullscreen and windowed mode.
## Called automatically at startup for release builds; exposed for a future
## settings menu to call at runtime.
func set_fullscreen(enabled: bool) -> void:
	var mode: DisplayServer.WindowMode = (
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	DisplayServer.window_set_mode(mode)
