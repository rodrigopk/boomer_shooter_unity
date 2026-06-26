extends GutTest

## Tests for the pure, side-effect-free parts of the Log autoload (ADR-0026):
## line formatting and level ordering. The file/stdout writes, push_warning/push_error
## routing, EventBus tracing, and the engine OS.add_logger hook are integration glue,
## verified by manual playtest like the rest of the autoloads.

const LoggerScript = preload("res://scripts/autoload/logger.gd")

const TS := "12:00:00"  # fixed timestamp so format assertions are deterministic


# ── format_line (pure static) ─────────────────────────────────────────────────

func test_format_line_includes_time_level_category_and_message() -> void:
	var line: String = LoggerScript.format_line(LoggerScript.Level.INFO, "Combat", "hit", TS)
	assert_eq(line, "[12:00:00][INFO][Combat] hit", "a categorised line carries time, level, category and message")


func test_format_line_omits_category_segment_when_empty() -> void:
	# Backward-compat: Log.write(msg) routes through format_line with an empty category and
	# must produce the same shape as the legacy "[time] message" output (plus the level tag).
	var line: String = LoggerScript.format_line(LoggerScript.Level.INFO, "", "plain", TS)
	assert_eq(line, "[12:00:00][INFO] plain", "an empty category must not emit an empty [] segment")


func test_format_line_renders_each_level_name() -> void:
	assert_string_contains(LoggerScript.format_line(LoggerScript.Level.DEBUG, "X", "m", TS), "[DEBUG]")
	assert_string_contains(LoggerScript.format_line(LoggerScript.Level.INFO, "X", "m", TS), "[INFO]")
	assert_string_contains(LoggerScript.format_line(LoggerScript.Level.WARN, "X", "m", TS), "[WARN]")
	assert_string_contains(LoggerScript.format_line(LoggerScript.Level.ERROR, "X", "m", TS), "[ERROR]")


# ── level ordering (the filter relies on this) ────────────────────────────────

func test_levels_are_ordered_by_increasing_severity() -> void:
	# _emit gates on `level >= min_level`, so the enum must be ascending in severity.
	assert_true(LoggerScript.Level.DEBUG < LoggerScript.Level.INFO, "DEBUG below INFO")
	assert_true(LoggerScript.Level.INFO < LoggerScript.Level.WARN, "INFO below WARN")
	assert_true(LoggerScript.Level.WARN < LoggerScript.Level.ERROR, "WARN below ERROR")


func test_level_name_lookup_covers_every_level() -> void:
	assert_eq(LoggerScript.level_name(LoggerScript.Level.DEBUG), "DEBUG")
	assert_eq(LoggerScript.level_name(LoggerScript.Level.INFO), "INFO")
	assert_eq(LoggerScript.level_name(LoggerScript.Level.WARN), "WARN")
	assert_eq(LoggerScript.level_name(LoggerScript.Level.ERROR), "ERROR")
