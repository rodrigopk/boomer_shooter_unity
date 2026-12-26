extends Node
## Leveled, category-tagged logger that mirrors to the Output panel and a file on disk
## (ADR-0026). Also traces every EventBus signal and captures engine-level errors.
##
## Log file: boomer-shooter-game/logs/game.log (gitignored, truncated each run).
## Only active in debug builds; in release the file is never opened and calls are cheap
## no-ops, so it is safe to leave logging in production code.
##
## Usage from any script:
##   Log.info("Combat", "hit %s for %d" % [target.name, dmg])
##   Log.warn("StateMachine", "unknown state — ignored")
##   Log.error("Save", "could not open slot %d" % slot)
##   Log.write("plain line")            # legacy alias, routes through INFO
##
## (Registered as "Log" not "Logger" — "Logger" is a Godot built-in class.)


## Severity, ascending. _emit gates on `level >= min_level`, so order matters.
enum Level { DEBUG, INFO, WARN, ERROR }

const _LEVEL_NAMES: Array[String] = ["DEBUG", "INFO", "WARN", "ERROR"]

const _LOG_PATH := "res://logs/game.log"

## Lines below this level are dropped. Lower it to DEBUG to see chatty per-frame events
## (e.g. bag cooldown); raise it to WARN to see only problems.
var min_level: Level = Level.DEBUG

var _file: FileAccess
## Custom engine logger registered with OS.add_logger(); kept referenced so it is not freed.
var _engine_logger: _EngineLogger
## True while _emit is calling push_warning/push_error for our own WARN/ERROR lines. The
## engine logger checks this and skips, so our messages aren't captured twice.
var _emitting := false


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
	info("Log", "=== session start · %s ===" % Time.get_datetime_string_from_system())
	_connect_event_bus()
	_install_engine_logger()


# ── public API ────────────────────────────────────────────────────────────────

func debug(category: String, message: String) -> void:
	_emit(Level.DEBUG, category, message)


func info(category: String, message: String) -> void:
	_emit(Level.INFO, category, message)


func warn(category: String, message: String) -> void:
	_emit(Level.WARN, category, message)


func error(category: String, message: String) -> void:
	_emit(Level.ERROR, category, message)


## Legacy alias kept so pre-ADR-0026 call sites keep working; routes through INFO with no
## category. Prefer the leveled methods above.
func write(message: String) -> void:
	_emit(Level.INFO, "", message)


# ── pure helpers (unit-tested) ─────────────────────────────────────────────────

static func level_name(level: Level) -> String:
	return _LEVEL_NAMES[level]


## Build the log line. Pure and side-effect-free so it is testable without a file or the
## engine (mirrors how FallDamage exposes its math as static functions, ADR-0025).
## An empty category omits the [category] segment entirely.
static func format_line(level: Level, category: String, message: String, timestamp: String) -> String:
	if category.is_empty():
		return "[%s][%s] %s" % [timestamp, level_name(level), message]
	return "[%s][%s][%s] %s" % [timestamp, level_name(level), category, message]


# ── internals ───────────────────────────────────────────────────────────────--

func _emit(level: Level, category: String, message: String) -> void:
	if level < min_level:
		return
	var line: String = format_line(level, category, message, Time.get_time_string_from_system())
	# Route WARN/ERROR through Godot's error stream so they appear in the editor
	# Debugger → Errors tab and survive a crash (the error stream is always flushed).
	# Guard so our own engine logger (OS.add_logger) doesn't re-capture these as
	# [Engine] errors — we already write the clean line to file below.
	match level:
		Level.WARN:
			_emitting = true
			push_warning(line)
			_emitting = false
		Level.ERROR:
			_emitting = true
			push_error(line)
			_emitting = false
		_:
			print(line)
	if _file == null:
		return
	_file.store_line(line)
	# Flush after every write so the file is readable even if the game crashes.
	_file.flush()


## Trace every EventBus signal in one place so cross-system events are logged with zero
## per-emit boilerplate (ADR-0026). Only EventBus is read here — emitters are untouched.
func _connect_event_bus() -> void:
	EventBus.enemy_died.connect(func(enemy: Node) -> void:
		info("Event", "enemy_died: %s" % _node_name(enemy)))
	EventBus.frozen_enemy_shattered.connect(func() -> void:
		debug("Event", "frozen_enemy_shattered"))
	EventBus.faction_engaged.connect(func(actor: Node, target: Node) -> void:
		info("Event", "faction_engaged: %s -> %s" % [_node_name(actor), _node_name(target)]))
	# The enemy already logs its own attacks and state changes at INFO, so these traces
	# are DEBUG to avoid doubling every line (ADR-0030).
	EventBus.enemy_attacked.connect(func(enemy: Node, kind: String) -> void:
		debug("Event", "enemy_attacked: %s (%s)" % [_node_name(enemy), kind]))
	EventBus.enemy_melee_swung.connect(func() -> void:
		debug("Event", "enemy_melee_swung"))
	EventBus.enemy_melee_hit.connect(func(target: Node3D) -> void:
		debug("Event", "enemy_melee_hit: %s" % _node_name(target)))
	EventBus.enemy_state_changed.connect(func(enemy: Node, from_state: String, to_state: String) -> void:
		debug("Event", "enemy_state_changed: %s %s -> %s" % [_node_name(enemy), from_state, to_state]))
	EventBus.player_health_changed.connect(func(current: int, max_health: int) -> void:
		info("Event", "player_health_changed: %d/%d" % [current, max_health]))
	EventBus.active_spell_changed.connect(func(spell: Resource) -> void:
		info("Event", "active_spell_changed: %s" % _obj_name(spell)))
	EventBus.spell_cast.connect(func(spell: Resource) -> void:
		info("Event", "spell_cast: %s" % _obj_name(spell)))
	EventBus.spell_projectile_hit.connect(func(spell: SpellData, target: Node3D) -> void:
		debug("Event", "spell_projectile_hit: %s -> %s" % [spell.display_name, _node_name(target)]))
	EventBus.held_wand_changed.connect(func(wand: Wand) -> void:
		info("Event", "held_wand_changed: %s" % _obj_name(wand)))
	EventBus.wand_charges_changed.connect(func(charges: int) -> void:
		info("Event", "wand_charges_changed: %d" % charges))
	# Fires continuously while the bag cooldown ticks — DEBUG so it does not flood INFO.
	EventBus.bag_cooldown_changed.connect(func(remaining: float, total: float) -> void:
		debug("Event", "bag_cooldown_changed: %.2f/%.2f" % [remaining, total]))
	EventBus.spell_fizzled.connect(func() -> void:
		info("Event", "spell_fizzled"))
	EventBus.wand_pickup_requested.connect(func(wand: Wand) -> void:
		info("Event", "wand_pickup_requested: %s" % _obj_name(wand)))
	EventBus.objective_activated.connect(func() -> void:
		info("Event", "objective_activated"))
	EventBus.objective_deactivated.connect(func() -> void:
		info("Event", "objective_deactivated"))
	EventBus.chain_pulled.connect(func() -> void:
		debug("Event", "chain_pulled"))
	EventBus.potion_consumed.connect(func() -> void:
		debug("Event", "potion_consumed"))
	EventBus.door_opened.connect(func(door: Node) -> void:
		debug("Event", "door_opened: %s" % _node_name(door)))
	EventBus.level_exit_reached.connect(func() -> void:
		info("Event", "level_exit_reached"))
	EventBus.player_died.connect(func() -> void:
		info("Event", "player_died"))


## Register an engine-level logger so engine errors, null accesses, failed @export wiring,
## and stray push_error/push_warning calls also land in game.log (with the originating
## function/file/line and a GDScript backtrace), not just stdout / the editor (ADR-0026).
func _install_engine_logger() -> void:
	if not ClassDB.class_exists("Logger"):
		return  # Pre-4.5 engine without the Logger class — skip gracefully.
	_engine_logger = _EngineLogger.new()
	_engine_logger.host = self
	OS.add_logger(_engine_logger)


## Called by the engine logger; writes a captured error straight to file under "Engine".
func _record_engine_error(text: String) -> void:
	if _file == null:
		return
	var line: String = format_line(Level.ERROR, "Engine", text, Time.get_time_string_from_system())
	_file.store_line(line)
	_file.flush()


func _node_name(n: Node) -> String:
	return n.name if is_instance_valid(n) else "<freed>"


## Best-effort label for a spell (Resource) or wand (RefCounted) — both expose
## display_name(); fall back to resource_name, then the class name.
func _obj_name(o: Object) -> String:
	if o == null:
		return "<none>"
	if o.has_method("display_name"):
		return str(o.display_name())
	if o is Resource and not (o as Resource).resource_name.is_empty():
		return (o as Resource).resource_name
	return o.get_class()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _file != null:
		_file.close()


## Bridges Godot's engine error stream into game.log. Inner class so the autoload stays a
## single file. Only _log_error is overridden; routine messages already reach stdout/file.
class _EngineLogger extends Logger:
	var host: Node  # the Log autoload, for _record_engine_error

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		# Skip errors that originate from our own WARN/ERROR push — already logged cleanly.
		if is_instance_valid(host) and host._emitting:
			return
		var detail: String = rationale if not rationale.is_empty() else code
		var text: String = "%s (%s:%d @ %s)" % [detail, file, line, function]
		for bt in script_backtraces:
			text += "\n" + bt.format(4)
		if is_instance_valid(host):
			host._record_engine_error(text)
