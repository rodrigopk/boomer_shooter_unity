extends Node
## Debug-only combat recorder (ADR-0030). Writes one JSON-Lines file per run to
## boomer-shooter-game/logs/telemetry/ so enemy behaviour can be analysed after play
## (see tools/analyze_telemetry.py).
##
## Dormant unless the game is launched with a user argument:
##   godot --path boomer-shooter-game -- --telemetry      (a human playthrough)
##   ... -- --bot ...                                     (bot playtests turn it on too)
## In release builds, or without a flag, it disables its own processing and does nothing.
##
## Each line is one JSON object with an "ev" (event) field:
##   meta   — first line: label + any metadata the runner supplied
##   s      — a 10 Hz sample of one actor: position, velocity, HP, AI state, target
##            distance ("td", -1 = no target) and line of sight to it ("los")
##   state  — an enemy AI state change
##   attack — an enemy attack ("ranged" cast or landed "melee" hit)
##   damage — any actor took damage, with the source actor if known
##   death  — an actor died
##   cast   — the player cast a spell
##   level  — one of the player's spells reached a new level
##   objective / end — objective switched on; run ended (outcome won/lost/timeout/...)
## "t" is game time in seconds since the run started.

## Seconds between position/state samples. 10 Hz is plenty to see movement patterns.
const SAMPLE_INTERVAL: float = 0.1
const OUT_DIR: String = "res://logs/telemetry"

## True when recording is switched on for this session.
var enabled: bool = false

var _file: FileAccess = null
var _run_active: bool = false
## The scene node the current run belongs to; a different current_scene ends the run.
var _scene: Node = null
var _t: float = 0.0
var _sample_accum: float = 0.0
## instance_id -> stable string id used in the file.
var _ids: Dictionary = {}
var _taken_ids: Dictionary = {}


func _ready() -> void:
	enabled = OS.is_debug_build() and is_enabled_by_args(OS.get_cmdline_user_args())
	if not enabled:
		set_physics_process(false)
		return
	EventBus.enemy_attacked.connect(_on_enemy_attacked)
	EventBus.enemy_state_changed.connect(_on_enemy_state_changed)
	EventBus.spell_cast.connect(_on_spell_cast)
	EventBus.spell_leveled_up.connect(_on_spell_leveled_up)
	EventBus.objective_activated.connect(func() -> void: _event({"ev": "objective"}))
	EventBus.player_died.connect(func() -> void: end_run("lost"))
	EventBus.level_exit_reached.connect(func() -> void: end_run("won"))
	Log.info("Telemetry", "Combat telemetry enabled → %s" % ProjectSettings.globalize_path(OUT_DIR))


# ── public API ────────────────────────────────────────────────────────────────

## Starts a run bound to `scene`. Called by the bot runner with a descriptive label and
## metadata; for ordinary play the recorder starts a run itself on each scene change.
func begin_run(label: String, meta: Dictionary = {}, scene: Node = null) -> void:
	if not enabled:
		return
	if _run_active:
		end_run("abandoned")
	_scene = scene if scene != null else get_tree().current_scene
	_t = 0.0
	_sample_accum = SAMPLE_INTERVAL  # sample on the first frame
	_ids.clear()
	_taken_ids.clear()
	var dir_abs: String = out_dir_from_args(OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(run_file_name(label, Time.get_datetime_string_from_system()))
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		Log.warn("Telemetry", "could not open %s" % path)
		return
	_run_active = true
	var head: Dictionary = {"ev": "meta", "label": label}
	head.merge(meta)
	_write(head)
	Log.info("Telemetry", "Run started: %s" % path)


## Ends the current run with an outcome ("won", "lost", "timeout", "abandoned").
## Safe to call when no run is active (later calls are ignored).
func end_run(outcome: String) -> void:
	if not _run_active:
		return
	_sample_all()  # final positions/HP
	_event({"ev": "end", "outcome": outcome})
	_run_active = false
	_file.close()
	_file = null
	Log.info("Telemetry", "Run ended: %s at t=%.1fs" % [outcome, _t])


## Closes an unfinished run when the game quits, so the file still ends with an
## "end" line (outcome "quit").
func _exit_tree() -> void:
	end_run("quit")


func is_recording() -> bool:
	return _run_active


## Seconds of game time since the current run started.
func run_time() -> float:
	return _t


# ── pure helpers (unit-tested) ────────────────────────────────────────────────

static func is_enabled_by_args(args: PackedStringArray) -> bool:
	return args.has("--telemetry") or args.has("--bot")


## Output folder: --telemetry-dir=<absolute path> if given (bot batches keep each
## batch separate), else logs/telemetry/.
static func out_dir_from_args(args: PackedStringArray) -> String:
	for a in args:
		if a.begins_with("--telemetry-dir="):
			return a.substr("--telemetry-dir=".length())
	return ProjectSettings.globalize_path(OUT_DIR)


static func make_sample(t: float, id: String, kind: String, state: String, pos: Vector3,
		vel: Vector3, hp: int, target_dist: float, los: bool) -> Dictionary:
	return {
		"ev": "s", "t": _r(t), "id": id, "k": kind, "st": state,
		"x": _r(pos.x), "y": _r(pos.y), "z": _r(pos.z),
		"vx": _r(vel.x), "vz": _r(vel.z), "hp": hp,
		"td": _r(target_dist) if target_dist >= 0.0 else -1.0,
		"los": 1 if los else 0,
	}


static func run_file_name(label: String, datetime: String) -> String:
	var stamp: String = datetime.replace("T", "_").replace(":", "-")
	var clean: String = ""
	for ch in label:
		clean += ch if (ch.is_valid_identifier() or ch.is_valid_int() or ch == "-") else "_"
	return "%s_%s.jsonl" % [stamp, clean]


static func encode(record: Dictionary) -> String:
	return JSON.stringify(record)


## Returns `base`, or base_2, base_3... if already used; records the result in `taken`.
static func unique_id(base: String, taken: Dictionary) -> String:
	var id: String = base
	var n: int = 2
	while taken.has(id):
		id = "%s_%d" % [base, n]
		n += 1
	taken[id] = true
	return id


static func _r(v: float) -> float:
	return snappedf(v, 0.01)


# ── recording loop ────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	var scene: Node = get_tree().current_scene
	if scene != _scene:
		# Scene changed (e.g. title → level, or a restart): close the old run and,
		# for ordinary play, open a new one for any scene that has a player in it.
		if _run_active:
			end_run("abandoned")
		_scene = scene
		if scene != null and get_tree().get_first_node_in_group("player") != null:
			begin_run(scene.scene_file_path.get_file().get_basename(), {"mode": "manual"}, scene)
	if not _run_active:
		return
	_t += delta
	_sample_accum += delta
	if _sample_accum >= SAMPLE_INTERVAL:
		_sample_accum = 0.0
		_sample_all()


func _sample_all() -> void:
	for f in Factions.Faction.values():
		for node in get_tree().get_nodes_in_group(Factions.group_name(f)):
			var actor := node as Node3D
			if actor != null and actor.is_inside_tree():
				_sample(actor)


func _sample(actor: Node3D) -> void:
	var id: String = _id_of(actor)
	var health: Health = Health.of(actor)
	var hp: int = health.current_health if health != null else 0
	var vel: Vector3 = actor.velocity if actor is CharacterBody3D else Vector3.ZERO
	var state: String = ""
	var target_dist: float = -1.0
	var los: bool = false
	if actor.has_method("current_state_name"):
		state = actor.current_state_name()
		var target: Node3D = actor.get_target()
		if target != null:
			target_dist = actor.global_position.distance_to(target.global_position)
			los = actor.has_line_of_sight_to(actor.body_center(target))
	_write(make_sample(_t, id, _kind_of(actor), state, actor.global_position, vel, hp, target_dist, los))


## Stable id for an actor, assigned on first sight. Also hooks its Health so every
## hit is recorded with its source (ADR-0018 lookup).
func _id_of(actor: Node) -> String:
	var key: int = actor.get_instance_id()
	if _ids.has(key):
		return _ids[key]
	var id: String = unique_id(str(actor.name), _taken_ids)
	_ids[key] = id
	var health: Health = Health.of(actor)
	if health != null:
		health.damaged.connect(_on_damaged.bind(actor))
		health.died.connect(_on_died.bind(actor))
	return id


func _kind_of(actor: Node) -> String:
	if actor.is_in_group("player"):
		return "player"
	if actor.has_method("archetype"):
		return actor.archetype()
	return "other"


func _event(record: Dictionary) -> void:
	if not _run_active:
		return
	record["t"] = _r(_t)
	_write(record)


func _write(record: Dictionary) -> void:
	if _file != null:
		_file.store_line(encode(record))


# ── signal handlers ───────────────────────────────────────────────────────────

func _on_enemy_attacked(enemy: Node, kind: String) -> void:
	if not _run_active:
		return
	_event({"ev": "attack", "id": _id_of(enemy), "kind": kind})


func _on_enemy_state_changed(enemy: Node, from_state: String, to_state: String) -> void:
	if not _run_active:
		return
	_event({"ev": "state", "id": _id_of(enemy), "from": from_state, "to": to_state})


func _on_spell_cast(spell: Resource) -> void:
	_event({"ev": "cast", "spell": spell.get("display_name") if spell != null else ""})


func _on_spell_leveled_up(spell: SpellData, level: int) -> void:
	_event({"ev": "level", "spell": spell.display_name, "level": level})


func _on_damaged(amount: int, source: Node, victim: Node) -> void:
	if not _run_active:
		return
	var rec: Dictionary = {"ev": "damage", "id": _id_of(victim), "k": _kind_of(victim), "amt": amount}
	if source != null and is_instance_valid(source):
		rec["src"] = _id_of(source)
		rec["sk"] = _kind_of(source)
	_event(rec)


func _on_died(victim: Node) -> void:
	_event({"ev": "death", "id": _id_of(victim), "k": _kind_of(victim)})
