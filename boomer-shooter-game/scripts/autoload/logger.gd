extends Node
## Writes log messages to both the Godot Output panel and a file on disk.
##
## Log file: boomer-shooter-game/logs/game.log (gitignored, truncated each run).
## Only active in debug builds; in release the file is never opened and
## Logger.log() calls are no-ops, so it is safe to leave calls in production code.
##
## Usage from any script:
##   Log.write("player spawned at %s" % position)
## (Registered as "Log" not "Logger" — "Logger" conflicts with a Godot built-in class.)


const _LOG_PATH := "res://logs/game.log"

var _file: FileAccess


func _ready() -> void:
	if not OS.is_debug_build():
		return
	var abs_path: String = ProjectSettings.globalize_path(_LOG_PATH)
	# Create the logs/ directory if it does not exist yet.
	DirAccess.make_dir_absolute(abs_path.get_base_dir())
	# WRITE mode truncates the file, so each run starts with a clean log.
	_file = FileAccess.open(abs_path, FileAccess.WRITE)
	if _file == null:
		push_warning("Logger: could not open log file at %s (error %s)" % [
			abs_path, FileAccess.get_open_error()
		])
		return
	write("=== session start · %s ===" % Time.get_datetime_string_from_system())


## Write a message to the Output panel and (in debug builds) to logs/game.log.
## Named "write" rather than "log" to avoid shadowing GDScript's built-in log() function.
func write(message: String) -> void:
	var line: String = "[%s] %s" % [Time.get_time_string_from_system(), message]
	print(line)
	if _file == null:
		return
	_file.store_line(line)
	# Flush after every write so the file is readable even if the game crashes.
	_file.flush()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _file != null:
		_file.close()
