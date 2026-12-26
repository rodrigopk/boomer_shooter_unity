extends Node

## Bot match runner (ADR-0030). Launch it headless to have the bot play one run:
##
##   godot --headless --fixed-fps 60 --path boomer-shooter-game \
##     res://scenes/debug/bot_match.tscn -- --bot \
##     --scene=res://scenes/levels/debug/torch_keep.tscn --route=res://scenes/levels/debug/torch_keep_bot_route.tres \
##     --profile=average --spell=fire --seed=7 --timeout=240
##
## It instances the play scene, attaches a BotPilot to its Player, records the run with
## CombatTelemetry, and quits when the run ends (won / lost / timeout). With
## --fixed-fps and --headless the game runs as fast as the CPU allows.
## tools/run_bot_matches.sh runs many of these.

const PROFILE_DIR: String = "res://resources/debug/bot_%s.tres"

var _scene_path: String = ""
var _timeout: float = 240.0
var _route: BotRoute = null
var _ending_frames: int = -1


func _ready() -> void:
	# Keep running when the game-over overlay pauses the tree, so we can still quit.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args: Dictionary = parse_args(OS.get_cmdline_user_args())
	_scene_path = args.get("scene", "res://scenes/levels/undercroft.tscn")
	_timeout = float(args.get("timeout", "240"))
	var seed_value: int = int(args.get("seed", "1"))
	var profile_name: String = args.get("profile", "average")
	seed(seed_value)

	var profile: BotProfile = load(PROFILE_DIR % profile_name) as BotProfile
	if args.has("route"):
		_route = load(args["route"]) as BotRoute
	var packed: PackedScene = load(_scene_path) as PackedScene
	if profile == null or packed == null:
		Log.error("BotMatch", "bad args: profile=%s scene=%s" % [profile_name, _scene_path])
		get_tree().quit(2)
		return

	var level: Node = packed.instantiate()
	add_child(level)
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var bot := BotPilot.new()
	bot.player = player
	bot.profile = profile
	bot.route = _route
	bot.rng.seed = seed_value
	bot.spell_index = BotPilot.spell_slot(args.get("spell", "fire"))
	add_child(bot)

	CombatTelemetry.begin_run(
		"%s_%s_%s_seed%d" % [_scene_path.get_file().get_basename(), profile_name,
			args.get("spell", "fire"), seed_value],
		{"mode": "bot", "scene": _scene_path, "profile": profile_name, "seed": seed_value},
		get_tree().current_scene)
	Log.info("BotMatch", "Started %s with %s bot (seed %d)" % [_scene_path, profile_name, seed_value])


func _physics_process(_delta: float) -> void:
	if _ending_frames >= 0:
		_ending_frames -= 1
		if _ending_frames <= 0:
			get_tree().quit(0)
		return
	if not CombatTelemetry.is_recording():
		_finish()
		return
	if _route != null and _route.win_by_clearing_enemies and _living_enemies() == 0:
		CombatTelemetry.end_run("won")
	elif CombatTelemetry.run_time() >= _timeout:
		CombatTelemetry.end_run("timeout")


func _finish() -> void:
	# A couple of frames' grace so the final log lines flush before quitting.
	_ending_frames = 2


func _living_enemies() -> int:
	var n: int = 0
	for f in Factions.Faction.values():
		if f == Factions.Faction.PLAYER:
			continue
		for node in get_tree().get_nodes_in_group(Factions.group_name(f)):
			var h: Health = Health.of(node)
			if h == null or not h.is_dead():
				n += 1
	return n


## Parses user args of the form --key=value into a Dictionary; bare --flags map to "true".
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for a in args:
		if not a.begins_with("--"):
			continue
		var body: String = a.substr(2)
		var eq: int = body.find("=")
		if eq < 0:
			out[body] = "true"
		else:
			out[body.substr(0, eq)] = body.substr(eq + 1)
	return out
