extends Node
## Builds res://scenes/levels/undercroft.tscn, Level 1 "The Undercroft", from the layout
## data below (ADR-0033). Run from the repo root:
##   godot --headless --path boomer-shooter-game res://tools/levels/build_undercroft.tscn
## Coordinates follow the approved 2D map (docs/plans/level-1-dungeon-entrance-map.md):
## 1 map square = 1 m, world x = map x, world z = map y (north = -z), y 0 = Tower Foot floor.
## Once the human hand-edits undercroft.tscn, re-run this only with their OK.

const SOURCE_SCENE := "res://scenes/levels/debug/torch_keep.tscn"
const OUT_SCENE := "res://scenes/levels/undercroft.tscn"
const SOURCE_ROUTE := "res://scenes/levels/debug/torch_keep_bot_route.tres"
const OUT_ROUTE := "res://scenes/levels/undercroft_bot_route.tres"
const WALL_TEX: Texture2D = preload("res://assets/textures/walls/wall_stone.png")
const FLOOR_TEX: Texture2D = preload("res://assets/textures/floors/floor_stone.png")
const DOOR_TEX: Texture2D = preload("res://assets/textures/props/door.png")
const DOOR_SCRIPT: Script = preload("res://scripts/door.gd")
const GATE_LEVER_SCRIPT: Script = preload("res://scripts/gate_lever.gd")
const OBJECTIVE_SWITCH_SCRIPT: Script = preload("res://scripts/objective_switch.gd")
const LOCKED_DOOR_SCRIPT: Script = preload("res://scripts/locked_door.gd")
const GARGOYLE: SpriteFrames = preload("res://assets/textures/props/gargoyle_chain.res")
const POTION_SCENE: PackedScene = preload("res://scenes/items/health_potion.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemies/enemy.tscn")
const TORCH_SCENE: PackedScene = preload("res://scenes/props/torch.tscn")
const PLATE_SCENE: PackedScene = preload("res://scenes/traps/pressure_plate.tscn")
const SPIKES_SCENE: PackedScene = preload("res://scenes/traps/spike_trap.tscn")
const BLADE_SCENE: PackedScene = preload("res://scenes/traps/swinging_blade.tscn")
const CHASER: Resource = preload("res://resources/enemies/melee_chaser.tres")
const ARCHER: Resource = preload("res://resources/enemies/goblin_archer.tres")
const CASTER: Resource = preload("res://resources/enemies/ranged_caster.tres")

const T: float = 0.45  # wall thickness, as in Torch Keep
const WALL_TILE := Vector2(2.0, 1.6)
const FLOOR_TILE := Vector2(2.0, 2.0)
const WATER_TINT := Color(0.35, 0.45, 0.55)
const STAIR_DROP: float = 9.6  # Torch Keep's spiral, top landing to chamber floor
## Where Torch Keep's stair sits, relative to its ExitVault, and its vault floor slab.
const STAIR_FLOOR_OFFSET := Vector3(0, -0.25, 0.5)
const TOWER_CENTRE := Vector3(12, STAIR_DROP, 22)  # the stair's top, so its chamber floor is 0
const DESCENT_CENTRE := Vector3(86, 0, 30)

## Rooms: rect in map coords (x, z, w, d), floor y, wall height. "open" lists openings per
## side as Vector3(from, to, top): from/to in absolute map coords along that wall (x for
## N/S walls, z for W/E walls), top in metres above this room's floor. "skip" lists sides
## with no wall at all.
var rooms: Array[Dictionary] = [
	{"name": "Gatehouse", "rect": Rect2(7, 28, 10, 8), "y": 0.0, "h": 4.0,
		"open": {"N": [Vector3(11, 13, 2.6)], "E": [Vector3(31, 34, 4)]}},
	{"name": "LongGallery", "rect": Rect2(17, 31, 20, 3), "y": 0.0, "h": 4.0, "skip": ["W", "E"],
		"open": {"N": [Vector3(22, 25, 4)], "S": [Vector3(30, 33, 4)]}},
	{"name": "LongGallery/NorthAlcove", "rect": Rect2(22, 28, 3, 3), "y": 0.0, "h": 4.0, "skip": ["S"]},
	{"name": "LongGallery/SouthAlcove", "rect": Rect2(30, 34, 3, 3), "y": 0.0, "h": 4.0, "skip": ["N"]},
	{"name": "GreatHall", "rect": Rect2(37, 22, 20, 20), "y": 0.0, "h": 6.0,
		"open": {"W": [Vector3(31, 34, 4)], "N": [Vector3(46, 48, 4.5)], "S": [Vector3(46, 48, 3)],
			"E": [Vector3(26.5, 30.5, 3), Vector3(35, 38, 3)]}},
	{"name": "Library", "rect": Rect2(39, 6, 16, 12), "y": 1.5, "h": 5.0,
		"open": {"S": [Vector3(46, 48, 3)]}},
	{"name": "FloodedCistern", "rect": Rect2(36, 46, 24, 20), "y": 0.0, "h": 6.0, "no_floor": true,
		"open": {"N": [Vector3(46, 48, 3)], "W": [Vector3(55, 57, 3)], "E": [Vector3(55, 57, 3)]}},
	{"name": "DrownedShrine", "rect": Rect2(28, 52, 6, 8), "y": 0.0, "h": 4.0,
		"open": {"E": [Vector3(55, 57, 3)]}},
	{"name": "OssuaryCrypt", "rect": Rect2(62, 46, 18, 20), "y": -1.0, "h": 4.0,
		"open": {"W": [Vector3(55, 57, 4)], "N": [Vector3(70, 72, 3)]}},
	{"name": "WardensCourt", "rect": Rect2(60, 20, 18, 20), "y": 0.0, "h": 6.0,
		"open": {"W": [Vector3(26.5, 30.5, 3), Vector3(35, 38, 3)], "S": [Vector3(70, 72, 3)],
			"E": [Vector3(29, 31, 3)]}},
]

## Passages join two rooms through matching openings: rect, floor height at the start
## and end of `axis` (a ramp when they differ), and the ceiling's absolute height.
var passages: Array[Dictionary] = [
	{"name": "TowerFoot/GatehouseDoorway", "rect": Rect2(11, 26.5, 2, 1.5), "axis": "z", "y0": 0.0, "y1": 0.0, "ceil": 2.6},
	{"name": "GreatHall/LibrarySteps", "rect": Rect2(46, 18, 2, 4), "axis": "z", "y0": 1.5, "y1": 0.0, "ceil": 4.5},
	{"name": "GreatHall/CisternPassage", "rect": Rect2(46, 42, 2, 4), "axis": "z", "y0": 0.0, "y1": 0.0, "ceil": 3.0},
	{"name": "DrownedShrine/Passage", "rect": Rect2(34, 55, 2, 2), "axis": "x", "y0": 0.0, "y1": 0.0, "ceil": 3.0},
	{"name": "OssuaryCrypt/CisternRamp", "rect": Rect2(60, 55, 2, 2), "axis": "x", "y0": 0.0, "y1": -1.0, "ceil": 3.0},
	{"name": "OssuaryCrypt/ShortcutFlat", "rect": Rect2(70, 44, 2, 2), "axis": "z", "y0": -1.0, "y1": -1.0, "ceil": 3.0},
	{"name": "OssuaryCrypt/ShortcutRamp", "rect": Rect2(70, 40, 2, 4), "axis": "z", "y0": 0.0, "y1": -1.0, "ceil": 3.0},
	{"name": "GreatHall/SealPassage", "rect": Rect2(57, 35, 3, 3), "axis": "x", "y0": 0.0, "y1": 0.0, "ceil": 3.0},
	{"name": "GreatHall/BarredWindow", "rect": Rect2(57, 26.5, 3, 4), "axis": "x", "y0": 1.0, "y1": 1.0, "ceil": 3.0, "sill": 0.0},
	{"name": "DescentLanding/CourtPassage", "rect": Rect2(78, 29, 2, 2), "axis": "x", "y0": 0.0, "y1": 0.0, "ceil": 3.0},
]

## Gates: a Door per passage. Position is the doorway's floor centre; yaw turns the
## door's local +Z toward its approach side (G1 north, S west, SC south).
var gates: Array[Dictionary] = [
	{"name": "CisternGate", "pos": Vector3(47, 0, 44), "yaw": 180.0, "width": 2.0, "objective": false},
	{"name": "SealGate", "pos": Vector3(58.5, 0, 36.5), "yaw": -90.0, "width": 3.0, "objective": true},
	{"name": "CryptShortcut", "pos": Vector3(71, -1, 46), "yaw": 0.0, "width": 2.0, "objective": true},
]

## Enemies from the approved map. y is the floor they stand on; they spawn 1 m above it.
## Tuned down from the map's first guess of 21 (13 + 8) after bot playtests: the level
## has no healing, so attrition decided most runs (see the map plan's area table).
var chasers: Array[Vector3] = [
	Vector3(9, 0, 34), Vector3(15, 0, 30), Vector3(23.5, 0, 29.5), Vector3(42, 0, 25),
	Vector3(52, 0, 39), Vector3(50, 1.5, 14),
	Vector3(65, -1, 49), Vector3(63, 0, 23)]
var casters: Array[Vector3] = [
	Vector3(55, 0, 24), Vector3(45, 3, 7.5), Vector3(37.5, 0, 62),
	Vector3(58.5, 0, 62), Vector3(77.5, -1, 61.5), Vector3(74, 1, 30)]

# Great Hall pillars and the south side of Warden's Court.
var archers: Array[Vector3] = [Vector3(47, 0, 36), Vector3(69, 0, 36)]

## Traps, each fired by its own plate (docs/plans/undercroft-traps.md). "pitch" tilts a
## plate to lie on a ramp. "slits" are the slots a blade hides in, cut into whichever box of
## `room` holds the slit's centre.
var traps: Array[Dictionary] = [
	# The plate's height up the steps matters: any lower, and an orc chasing the player down
	# treads on it just as the player crosses the spikes.
	{"name": "LibrarySteps", "scene": SPIKES_SCENE, "pos": Vector3(47, 0, 23.4), "yaw": 0.0,
		"plate": Vector3(46.55, 1.2375, 18.7), "pitch": rad_to_deg(atan2(1.5, 4.0))},
	{"name": "CryptEntry", "scene": BLADE_SCENE, "pos": Vector3(67.3, 3, 55.15), "yaw": 90.0,
		"plate": Vector3(63.7, -1, 56), "pitch": 0.0, "room": "OssuaryCrypt",
		"slits": [
			{"pos": Vector3(67.3, 3.18, 53.45), "size": Vector3(0.24, 0.5, 3.3)},
			{"pos": Vector3(67.3, 1.78, 52.1), "size": Vector3(0.24, 2.6, 0.18)}]},
]

## Wall torches, as (x, floor y, z), 0.575 m in from the wall line (0.35 m off its face).
## Only two in the Ossuary Crypt, so it reads as the dark part of the level.
var torches: Array[Vector3] = [
	Vector3(7.575, 0, 31), Vector3(12, 0, 35.425),
	Vector3(20, 0, 33.425), Vector3(28, 0, 31.575),
	Vector3(37.575, 0, 26), Vector3(37.575, 0, 38), Vector3(53, 0, 22.575), Vector3(53, 0, 41.425),
	Vector3(42, 1.5, 17.425), Vector3(52, 1.5, 17.425), Vector3(44, 3, 6.575), Vector3(50, 3, 6.575),
	Vector3(36.575, 0, 52), Vector3(59.425, 0, 52), Vector3(42, 0, 65.425), Vector3(54, 0, 65.425),
	Vector3(52, 0, 46.575),
	Vector3(28.575, 0, 56),
	Vector3(62.575, -1, 49), Vector3(79.425, -1, 52),
	Vector3(76, -1, 65.425),
	Vector3(60.575, 0, 23), Vector3(60.575, 0, 33), Vector3(77.425, 0, 23), Vector3(77.425, 0, 37),
	Vector3(66, 0, 20.575), Vector3(66, 0, 39.425)]

## The bot playtest route (ADR-0030) between the two stairs, as (x, floor y, z). "L1"
## and "L2" mark the lever interact points, 0.26 m in front of each lever as in Torch
## Keep. The Library leg climbs the west balcony ramp; the court leg crosses the dais on
## its ramp line (z 30), since the dais's other edges are a 1 m step. It walks around both
## pressure plates: past the Library steps' east side and the Crypt entry's south side.
var route_middle: Array = [
	Vector3(12, 0, 27.2), Vector3(12, 0, 32), Vector3(20, 0, 32.5), Vector3(37, 0, 32.5),
	Vector3(39, 0, 32.5), Vector3(41.5, 0, 34.5), Vector3(47, 0, 34.5),
	Vector3(47.55, 0.3, 21.2), Vector3(47.55, 1.5, 17),
	Vector3(47, 1.5, 15), Vector3(39.75, 1.5, 13.5), Vector3(39.75, 3, 8.5),
	["L1", Vector3(40.6, 3, 7.025)],
	Vector3(39.75, 3, 8.5), Vector3(39.75, 1.5, 13.5), Vector3(47, 1.5, 15),
	Vector3(47.55, 1.5, 17), Vector3(47.55, 0.3, 21.2), Vector3(47, 0, 33), Vector3(47, 0, 44), Vector3(47, 0, 47.5), Vector3(58.5, 0, 47.5),
	Vector3(58.5, 0, 56), Vector3(61.8, -0.9, 56.5), Vector3(63.7, -1, 57.5), Vector3(68, -1, 57), Vector3(71, -1, 57), Vector3(71, -1, 60),
	Vector3(73.5, -1, 60),
	["L2", Vector3(78.975, -1, 64.4)],
	Vector3(73.5, -1, 60), Vector3(71, -1, 60), Vector3(71, -1, 46), Vector3(71, 0, 40),
	Vector3(68.5, 0, 33), Vector3(68, 0, 30), Vector3(73, 1, 30), Vector3(78, 0, 30),
	Vector3(81, 0, 30), Vector3(81, 0, 34.6)]

var _materials: Dictionary = {}
var _slit_material: StandardMaterial3D
var _root: Node3D
var _source: Node


func _ready() -> void:
	build()
	get_tree().quit()


func build() -> void:
	_source = (load(SOURCE_SCENE) as PackedScene).instantiate()
	_root = Node3D.new()
	_root.name = "Undercroft"
	for keep: String in ["Player", "Hud", "GameOverOverlay", "WorldEnvironment", "FillLight"]:
		_adopt(_source.get_node(keep), _root)
	for area: String in ["TowerFoot", "TowerLanding", "Gatehouse", "LongGallery", "GreatHall",
			"Library", "FloodedCistern", "DrownedShrine", "OssuaryCrypt", "BoneChapel",
			"WardensCourt", "DescentLanding", "DescentStair", "Gates", "Levers", "Traps", "Enemies"]:
		var group := Node3D.new()
		group.name = area
		_root.add_child(group)
	for room: Dictionary in rooms:
		_build_room(room)
	for passage: Dictionary in passages:
		_build_passage(passage)
	_build_details()
	_build_stairs()
	_build_gates()
	_build_levers()
	_build_locked_door()
	_build_level_exit()
	_build_traps()
	_build_enemies()
	_add_potion("GreatHall", Vector3(43.5, 0, 27), false)
	_add_potion("DrownedShrine", Vector3(31, 0, 56), true)
	_build_torches()
	_place_player()
	_retile(_root)
	_claim(_root)
	_localize_resources(_root)
	_save()
	_save_route()
	_source.free()


# ── Rooms and passages ────────────────────────────────────────────────────────

func _build_room(room: Dictionary) -> void:
	var parent: Node3D = _group(room["name"])
	var r: Rect2 = room["rect"]
	var y: float = room["y"]
	var h: float = room["h"]
	var skip: Array = room.get("skip", [])
	var open: Dictionary = room.get("open", {})
	if not room.get("no_floor", false):
		_slab(parent, "Floor", r, y - 0.5, y, FLOOR_TEX)
	_slab(parent, "Ceiling", r, y + h, y + h + 0.5, FLOOR_TEX)
	for side: String in ["N", "S", "W", "E"]:
		if side in skip:
			continue
		_wall(parent, side + "Wall", r, side, y, h, open.get(side, []))


## One side of a room. N/S walls run the full width plus the corners; W/E walls fit
## between them, so corners never overlap.
func _wall(parent: Node3D, label: String, r: Rect2, side: String, y: float, h: float, openings: Array) -> void:
	var along_x: bool = side == "N" or side == "S"
	var start: float = r.position.x - T / 2.0 if along_x else r.position.y + T / 2.0
	var length: float = r.size.x + T if along_x else r.size.y - T
	var line: float = 0.0
	match side:
		"N": line = r.position.y
		"S": line = r.end.y
		"W": line = r.position.x
		"E": line = r.end.x
	var local: Array[Vector3] = []
	for o: Vector3 in openings:
		local.append(Vector3(o.x - start, o.y - start, o.z))
	var i: int = 0
	for seg: Rect2 in LevelGeometry.wall_segments(length, h, local):
		var centre_along: float = start + seg.position.x + seg.size.x / 2.0
		var centre_y: float = y + seg.position.y + seg.size.y / 2.0
		var box := CSGBox3D.new()
		box.name = "%s%d" % [label, i]
		box.use_collision = true
		if along_x:
			box.position = Vector3(centre_along, centre_y, line)
			box.size = Vector3(seg.size.x, seg.size.y, T)
		else:
			box.position = Vector3(line, centre_y, centre_along)
			box.size = Vector3(T, seg.size.y, seg.size.x)
		box.material = _mat(WALL_TEX, LevelGeometry.uv_scale(seg.size, WALL_TILE))
		parent.add_child(box)
		i += 1


func _build_passage(p: Dictionary) -> void:
	var parent: Node3D = _group(p["name"])
	var r: Rect2 = p["rect"]
	var y0: float = p["y0"]
	var y1: float = p["y1"]
	var ceil_y: float = p["ceil"]
	var along_x: bool = p["axis"] == "x"
	if p.has("sill"):
		_slab(parent, "Sill", r, p["sill"], y0, WALL_TEX)
	elif is_equal_approx(y0, y1):
		_slab(parent, "Floor", r, y0 - 0.5, y0, FLOOR_TEX)
	else:
		var centre: Vector2 = r.get_center()
		var a := Vector3(r.position.x, y0, centre.y) if along_x else Vector3(centre.x, y0, r.position.y)
		var b := Vector3(r.end.x, y1, centre.y) if along_x else Vector3(centre.x, y1, r.end.y)
		var low: Vector3 = a if y0 < y1 else b
		var high: Vector3 = b if y0 < y1 else a
		_ramp(parent, "Ramp", low, high, r.size.y if along_x else r.size.x)
	_slab(parent, "Ceiling", r, ceil_y, ceil_y + 0.5, FLOOR_TEX)
	var bottom: float = minf(y0, y1) - 0.5
	var side_h: float = ceil_y - bottom
	for k: int in 2:
		var box := CSGBox3D.new()
		box.name = "SideWall%d" % k
		box.use_collision = true
		if along_x:
			var z: float = r.position.y - T / 2.0 if k == 0 else r.end.y + T / 2.0
			box.position = Vector3(r.get_center().x, bottom + side_h / 2.0, z)
			box.size = Vector3(r.size.x, side_h, T)
		else:
			var x: float = r.position.x - T / 2.0 if k == 0 else r.end.x + T / 2.0
			box.position = Vector3(x, bottom + side_h / 2.0, r.get_center().y)
			box.size = Vector3(T, side_h, r.size.y)
		box.material = _mat(WALL_TEX, LevelGeometry.uv_scale(Vector2(maxf(r.size.x, r.size.y), side_h), WALL_TILE))
		parent.add_child(box)


# ── Height changes, pillars, inner walls, the pool, the window ─────────────────

func _build_details() -> void:
	var hall: Node3D = _group("GreatHall")
	for x: float in [42.0, 52.0]:
		for z: float in [27.0, 32.0, 37.0]:
			_pillar(hall, Vector3(x, 0, z), 0.65, 6.0)
	# Library balcony (+3, i.e. 1.5 m above the Library floor) with a ramp at each end.
	var library: Node3D = _group("Library")
	_slab(library, "Balcony", Rect2(39, 6, 16, 3), 1.5, 3.0, FLOOR_TEX)
	_ramp(library, "WestBalconyRamp", Vector3(39.75, 1.5, 12.5), Vector3(39.75, 3.0, 9.0), 1.5)
	_ramp(library, "EastBalconyRamp", Vector3(54.25, 1.5, 12.5), Vector3(54.25, 3.0, 9.0), 1.5)
	# Flooded Cistern: solid walkways from the pool floor (-1.5) up to 0, pool at -1.5.
	var cistern: Node3D = _group("FloodedCistern")
	for w: Rect2 in [Rect2(36, 46, 24, 3), Rect2(36, 63, 24, 3), Rect2(36, 49, 3, 14),
			Rect2(57, 49, 3, 14), Rect2(39, 55, 18, 2), Rect2(47, 49, 2, 14)]:
		_slab(cistern, "Walkway", w, -1.5, 0.0, FLOOR_TEX)
	var pool := _slab(cistern, "PoolFloor", Rect2(39, 49, 18, 14), -2.0, -1.5, FLOOR_TEX)
	pool.material = _mat(FLOOR_TEX, LevelGeometry.uv_scale(Vector2(18, 14), FLOOR_TILE), WATER_TINT)
	# The bridges split the pool into four basins. Every basin side is a 2 m ramp
	# (about 37°, under the player's 45° walkable limit), so whoever falls in can walk
	# out in any direction. There's no step-up, and a jump only clears about 1 m.
	for basin: Rect2 in [Rect2(39, 49, 8, 6), Rect2(49, 49, 8, 6), Rect2(39, 57, 8, 6), Rect2(49, 57, 8, 6)]:
		_basin_ramps(cistern, basin, -1.5, 2.0)
	# Ossuary Crypt burial-niche walls, and the Bone Chapel's walls inside it.
	var crypt: Node3D = _group("OssuaryCrypt")
	for seg: Array in [[Vector2(62, 52), Vector2(69, 52)], [Vector2(73, 46), Vector2(73, 55)],
			[Vector2(62, 60), Vector2(65, 60)], [Vector2(62, 63), Vector2(65, 63)],
			[Vector2(76, 46), Vector2(76, 49)], [Vector2(66, 59), Vector2(69, 59)]]:
		_inner_wall(crypt, "NicheWall", seg[0], seg[1], -1.0, 4.0)
	var chapel: Node3D = _group("BoneChapel")
	for seg: Array in [[Vector2(72, 58), Vector2(80, 58)], [Vector2(72, 58), Vector2(72, 59)],
			[Vector2(72, 61), Vector2(72, 66)]]:
		_inner_wall(chapel, "ChapelWall", seg[0], seg[1], -1.0, 4.0)
	# Warden's dais (+1) with a ramp on each side of the route.
	var court: Node3D = _group("WardensCourt")
	_slab(court, "Dais", Rect2(71, 26, 4, 8), 0.0, 1.0, FLOOR_TEX)
	_ramp(court, "DaisWestRamp", Vector3(68.5, 0, 30), Vector3(71, 1, 30), 2.0)
	_ramp(court, "DaisEastRamp", Vector3(77.5, 0, 30), Vector3(75, 1, 30), 2.0)
	# Barred window: thin bars to look through, and an invisible world-layer blocker so
	# movement, bolts and enemy line-of-sight all stop here (plan Review Focus 1).
	var window: Node3D = _group("GreatHall/BarredWindow")
	var z: float = 26.65
	var bar_index: int = 0
	while z < 30.4:
		var bar := CSGCylinder3D.new()
		bar.name = "Bar%d" % bar_index
		bar.radius = 0.06
		bar.height = 2.0
		bar.sides = 6
		bar.position = Vector3(58.5, 2.0, z)
		bar.material = _mat(WALL_TEX, Vector3.ONE, Color(0.45, 0.45, 0.5))
		window.add_child(bar)
		z += 0.3
		bar_index += 1
	var blocker := StaticBody3D.new()
	blocker.name = "Blocker"
	blocker.collision_layer = 1
	blocker.position = Vector3(58.5, 2.0, 28.5)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.3, 2.0, 4.0)
	shape.shape = box_shape
	blocker.add_child(shape)
	window.add_child(blocker)


# ── Spiral stairs, copied from Torch Keep ──────────────────────────────────────

func _build_stairs() -> void:
	var source_stair: Node3D = _source.get_node("ExitVault/SpiralStair")
	var source_floor: Node3D = _source.get_node("ExitVault/Floor")
	# Tower: chamber floor at 0 is the Tower Foot; the top landing (+9.6) is a closed room.
	var tower: Node3D = source_stair.duplicate()
	tower.name = "SpiralStair"
	_group("TowerFoot").add_child(tower)
	tower.position = TOWER_CENTRE
	_open_chamber_door(tower)
	var landing: Node3D = _group("TowerLanding")
	_stair_landing(landing, source_floor, TOWER_CENTRE, 3.5, {})
	_stair_guard(landing, TOWER_CENTRE)
	# Descent: the top is level with the court (0); the chamber at -9.6 holds the exit.
	var descent: Node3D = source_stair.duplicate()
	descent.name = "SpiralStair"
	_group("DescentStair").add_child(descent)
	descent.position = DESCENT_CENTRE
	_stair_landing(_group("DescentLanding"), source_floor, DESCENT_CENTRE, 4.0,
		{"W": [Vector3(29, 31, 3)]})
	_stair_guard(_group("DescentLanding"), DESCENT_CENTRE)


## Makes a stair top safe to walk around. A stone newel column fills the spiral's open
## centre, capped 1 m above the landing, so nobody drops 9.6 m down the well. A 1 m
## parapet rings the landing's stair hole (r 3.8), with a gap where the player steps
## onto the top step (rim angles -10° to 60°, with 0° east and +90° south).
func _stair_guard(parent: Node3D, centre: Vector3) -> void:
	var newel := CSGCylinder3D.new()
	newel.name = "Newel"
	newel.use_collision = true
	newel.radius = 1.2
	newel.sides = 12
	newel.height = STAIR_DROP + 1.0
	newel.position = centre + Vector3(0, 1.0 - newel.height / 2.0, 0)
	newel.material = _mat(WALL_TEX, LevelGeometry.uv_scale(Vector2(TAU * 1.2, newel.height), WALL_TILE))
	parent.add_child(newel)
	const RADIUS: float = 3.9
	const STEP_DEG: float = 10.0
	var i: int = 0
	var deg: float = -180.0 + STEP_DEG / 2.0
	while deg < 180.0:
		if deg < -10.0 or deg > 60.0:
			var a: float = deg_to_rad(deg)
			var post := CSGBox3D.new()
			post.name = "Parapet%02d" % i
			post.use_collision = true
			post.size = Vector3(TAU * RADIUS * STEP_DEG / 360.0 + 0.02, 1.0, 0.2)
			post.basis = Basis(Vector3.UP, -(a + PI / 2.0))  # local x along the rim
			post.position = centre + Vector3(cos(a) * RADIUS, 0.5, sin(a) * RADIUS)
			post.material = _mat(WALL_TEX, Vector3.ONE)
			parent.add_child(post)
			i += 1
		deg += STEP_DEG


## Replaces the Tower Foot chamber's south wall with one that has a 2 m doorway to the
## Gatehouse passage.
func _open_chamber_door(stair: Node3D) -> void:
	var chamber: Node3D = stair.get_node("SquareExitChamber")
	var old: CSGBox3D = chamber.get_node("SouthWall")
	var length: float = old.size.x
	var h: float = old.size.y
	var base: Vector3 = old.position - Vector3(length / 2.0, h / 2.0, 0)
	var doorway: Array[Vector3] = [Vector3(length / 2.0 - 1.0, length / 2.0 + 1.0, 2.6)]
	var i: int = 0
	for seg: Rect2 in LevelGeometry.wall_segments(length, h, doorway):
		var box := CSGBox3D.new()
		box.name = "SouthWall%d" % i
		box.use_collision = true
		box.position = base + Vector3(seg.position.x + seg.size.x / 2.0, seg.position.y + seg.size.y / 2.0, 0)
		box.size = Vector3(seg.size.x, seg.size.y, old.size.z)
		box.material = _mat(WALL_TEX, LevelGeometry.uv_scale(seg.size, WALL_TILE))
		chamber.add_child(box)
		i += 1
	chamber.remove_child(old)
	old.free()


## A 12×10 room around the top of a stair: Torch Keep's vault floor slab (with its
## stairwell hole), plus walls and a ceiling.
func _stair_landing(parent: Node3D, source_floor: Node3D, centre: Vector3, h: float, openings: Dictionary) -> void:
	var floor_copy: Node3D = source_floor.duplicate()
	floor_copy.name = "StairwellFloor"
	parent.add_child(floor_copy)
	floor_copy.position = centre + STAIR_FLOOR_OFFSET
	var r := Rect2(centre.x - 6.0, centre.z - 4.5, 12.0, 10.0)
	_slab(parent, "Ceiling", r, centre.y + h, centre.y + h + 0.5, FLOOR_TEX)
	for side: String in ["N", "S", "W", "E"]:
		_wall(parent, side + "Wall", r, side, centre.y, h, openings.get(side, []))


# ── Gameplay: gates, levers, locked door, exit, enemies, torches ──────────────

func _build_gates() -> void:
	for g: Dictionary in gates:
		var door := Node3D.new()
		door.name = g["name"]
		door.set_script(DOOR_SCRIPT)
		door.position = g["pos"]
		door.rotation_degrees.y = g["yaw"]
		var mesh := CSGBox3D.new()
		mesh.name = "DoorMesh"
		mesh.use_collision = true
		mesh.size = Vector3(g["width"], 3.0, 0.3)
		mesh.position = Vector3(0, 1.5, 0)
		mesh.material = _door_material()
		door.add_child(mesh)
		_group("Gates").add_child(door)
		door.set("door_mesh", mesh)
		door.set("follows_level_objective", g["objective"])


func _build_levers() -> void:
	# L1 on the balcony's north wall (face at z 6.225), L2 on the Bone Chapel's east wall
	# (face at x 79.775). Each lever sits 0.54 m off the face so its gargoyle, at local
	# z -0.53, is flush with the stone as in Torch Keep.
	var library: Area3D = _lever("LibraryLever", GATE_LEVER_SCRIPT, Vector3(40.6, 4.35, 6.765), 0.0)
	library.set("gate", _root.get_node("Gates/CisternGate"))
	_lever("ChapelLever", OBJECTIVE_SWITCH_SCRIPT, Vector3(79.235, 0.35, 64.4), -90.0)


func _lever(label: String, script: Script, pos: Vector3, yaw: float) -> Area3D:
	var lever := Area3D.new()
	lever.name = label
	lever.set_script(script)
	lever.collision_layer = 0
	lever.collision_mask = 2  # the player's layer
	lever.position = pos
	lever.rotation_degrees.y = yaw
	var sprite := AnimatedSprite3D.new()
	sprite.name = "Gargoyle"
	sprite.position = Vector3(0, 0, -0.53)
	sprite.pixel_size = 0.0125
	sprite.double_sided = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = GARGOYLE
	sprite.animation = &"pull_down"
	lever.add_child(sprite)
	lever.add_child(_box_shape(Vector3(0.8, 0.8, 0.8)))
	_group("Levers").add_child(lever)
	lever.set("chain_sprite", sprite)
	return lever


## The tower's top door: a solid slab on the landing's east wall that never opens, and a
## LockedDoor area in front of it that shows the "closed" prompt.
func _build_locked_door() -> void:
	var landing: Node3D = _group("TowerLanding")
	var face_x: float = TOWER_CENTRE.x + 6.0 - T / 2.0
	var slab := CSGBox3D.new()
	slab.name = "DoorSlab"
	slab.use_collision = true
	slab.size = Vector3(2.0, 3.0, 0.3)
	slab.basis = Basis(Vector3.UP, -PI / 2.0)  # front (+Z) face looks west, into the room
	slab.position = Vector3(face_x - 0.15, TOWER_CENTRE.y + 1.5, 21.0)
	slab.material = _door_material()
	landing.add_child(slab)
	var area := Area3D.new()
	area.name = "LockedDoor"
	area.set_script(LOCKED_DOOR_SCRIPT)
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = Vector3(face_x - 1.0, TOWER_CENTRE.y + 1.25, 21.0)
	area.add_child(_box_shape(Vector3(2.0, 2.5, 3.0)))
	landing.add_child(area)


## Torch Keep's LevelExit, moved to the same spot relative to the Descent stair.
func _build_level_exit() -> void:
	var source_exit: Node3D = _source.get_node("LevelExit")
	var vault: Node3D = _source.get_node("ExitVault")
	var stair: Node3D = _source.get_node("ExitVault/SpiralStair")
	var offset: Vector3 = source_exit.position - (vault.transform * stair.transform).origin
	var exit: Node3D = source_exit.duplicate()
	exit.name = "LevelExit"
	_group("DescentStair").add_child(exit)
	exit.position = DESCENT_CENTRE + offset


func _add_potion(room: String, spot: Vector3, medium: bool) -> void:
	var potion: Area3D = POTION_SCENE.instantiate()
	potion.position = spot
	potion.set("medium", medium)
	_group(room).add_child(potion)


func _build_traps() -> void:
	for t: Dictionary in traps:
		var trap := (t["scene"] as PackedScene).instantiate() as Trap
		trap.name = "%sTrap" % t["name"]
		trap.position = t["pos"]
		trap.rotation_degrees.y = t["yaw"]
		_group("Traps").add_child(trap)
		var plate := PLATE_SCENE.instantiate() as PressurePlate
		plate.name = "%sPlate" % t["name"]
		plate.position = t["plate"]
		plate.rotation_degrees.x = t["pitch"]
		_group("Traps").add_child(plate)
		plate.traps = [trap]
		for slit: Dictionary in t.get("slits", []):
			_cut_slit(t["room"], slit["pos"], slit["size"])


## Cuts a dark slot into the box of `room` that contains `centre`. A CSG child set to
## subtract carves its shape out of its parent.
func _cut_slit(room: String, centre: Vector3, size: Vector3) -> void:
	for child: Node in _group(room).get_children():
		var box := child as CSGBox3D
		if box == null or not AABB(box.position - box.size / 2.0, box.size).has_point(centre):
			continue
		var slit := CSGBox3D.new()
		slit.name = "BladeSlit"
		slit.operation = CSGShape3D.OPERATION_SUBTRACTION
		slit.position = centre - box.position
		slit.size = size
		if _slit_material == null:
			_slit_material = StandardMaterial3D.new()
			_slit_material.albedo_color = Color(0.045, 0.033, 0.045)
		slit.material = _slit_material
		box.add_child(slit)
		return
	Log.error("Builder", "no box in %s for the slit at %s" % [room, centre])


func _build_enemies() -> void:
	var i: int = 0
	for spots: Array in [[chasers, CHASER, "Chaser"], [casters, CASTER, "Caster"],
			[archers, ARCHER, "Archer"]]:
		for spot: Vector3 in spots[0]:
			var enemy: Node3D = ENEMY_SCENE.instantiate()
			enemy.name = "%s%02d" % [spots[2], i]
			enemy.position = spot + Vector3(0, 1, 0)
			enemy.set("data", spots[1])
			_group("Enemies").add_child(enemy)
			i += 1


func _build_torches() -> void:
	var i: int = 0
	for spot: Vector3 in torches:
		var torch: Node3D = TORCH_SCENE.instantiate()
		torch.name = "Torch%02d" % i
		torch.position = spot + Vector3(0, 2.1, 0)
		_group(_area_at(spot)).add_child(torch)
		i += 1


## The area group a map point belongs to, for tidy scene organisation.
func _area_at(p: Vector3) -> String:
	if Rect2(72, 58, 8, 8).has_point(Vector2(p.x, p.z)):
		return "BoneChapel"
	for room: Dictionary in rooms:
		var r: Rect2 = room["rect"]
		if r.grow(0.01).has_point(Vector2(p.x, p.z)):
			return (room["name"] as String).get_slice("/", 0)
	return "Gates"


func _door_material() -> StandardMaterial3D:
	return _mat(DOOR_TEX, Vector3.ONE)


func _box_shape(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	return shape


func _place_player() -> void:
	var player: Node3D = _root.get_node("Player")
	# At the foot of the tower stair, facing south towards the Gatehouse doorway.
	player.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(11.0, 0.1, 24.5))


# ── Building blocks ───────────────────────────────────────────────────────────

func _group(path: String) -> Node3D:
	var node: Node3D = _root
	for part: String in path.split("/"):
		var next: Node3D = node.get_node_or_null(part) as Node3D
		if next == null:
			next = Node3D.new()
			next.name = part
			node.add_child(next)
		node = next
	return node


## A horizontal slab covering `r` from y `bottom` to `top`.
func _slab(parent: Node3D, label: String, r: Rect2, bottom: float, top: float, tex: Texture2D) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.name = label
	box.use_collision = true
	box.position = Vector3(r.get_center().x, (bottom + top) / 2.0, r.get_center().y)
	box.size = Vector3(r.size.x, top - bottom, r.size.y)
	box.material = _mat(tex, LevelGeometry.uv_scale(r.size, FLOOR_TILE if tex == FLOOR_TEX else WALL_TILE))
	parent.add_child(box)
	return box


## Four ramps lining a sunken rect: each runs from the rect's edge at floor 0 down to
## `depth`, `run` metres in, across the full side.
func _basin_ramps(parent: Node3D, r: Rect2, depth: float, run: float) -> void:
	var c: Vector2 = r.get_center()
	var sides: Array = [
		[Vector3(c.x, 0, r.position.y), Vector3(c.x, depth, r.position.y + run), r.size.x],
		[Vector3(c.x, 0, r.end.y), Vector3(c.x, depth, r.end.y - run), r.size.x],
		[Vector3(r.position.x, 0, c.y), Vector3(r.position.x + run, depth, c.y), r.size.y],
		[Vector3(r.end.x, 0, c.y), Vector3(r.end.x - run, depth, c.y), r.size.y]]
	for side: Array in sides:
		_ramp(parent, "PoolRamp", side[1], side[0], side[2])


func _pillar(parent: Node3D, base: Vector3, radius: float, h: float) -> void:
	var column := CSGCylinder3D.new()
	column.name = "Pillar"
	column.use_collision = true
	column.radius = radius
	column.height = h
	column.sides = 8
	column.position = base + Vector3(0, h / 2.0, 0)
	column.material = _mat(WALL_TEX, LevelGeometry.uv_scale(Vector2(TAU * radius, h), WALL_TILE))
	parent.add_child(column)


func _ramp(parent: Node3D, label: String, low: Vector3, high: Vector3, width: float) -> void:
	var box := CSGBox3D.new()
	box.name = label
	box.use_collision = true
	box.size = LevelGeometry.ramp_size(low, high, width, 0.3)
	box.transform = LevelGeometry.ramp_box(low, high, width, 0.3)
	box.material = _mat(FLOOR_TEX, LevelGeometry.uv_scale(Vector2(box.size.x, box.size.z), FLOOR_TILE))
	parent.add_child(box)


func _inner_wall(parent: Node3D, label: String, a: Vector2, b: Vector2, y: float, h: float) -> void:
	var length: float = a.distance_to(b) + 0.3
	var horizontal: bool = is_equal_approx(a.y, b.y)
	var centre: Vector2 = (a + b) / 2.0
	var box := CSGBox3D.new()
	box.name = label
	box.use_collision = true
	box.position = Vector3(centre.x, y + h / 2.0, centre.y)
	box.size = Vector3(length, h, 0.3) if horizontal else Vector3(0.3, h, length)
	box.material = _mat(WALL_TEX, LevelGeometry.uv_scale(Vector2(length, h), WALL_TILE))
	parent.add_child(box)


## Shares one material per (texture, tiling, tint) so the saved scene stays small.
func _mat(tex: Texture2D, uv: Vector3, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key: String = "%s|%.2f|%.2f|%s" % [tex.resource_path, uv.x, uv.y, tint.to_html()]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.albedo_color = tint
		m.uv1_scale = uv
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_materials[key] = m
	return _materials[key]


## Re-tiles every box this builder made so its main faces (the pair facing along the
## box's thinnest axis: a wall's sides, a floor's top) get square-on texture tiling.
func _retile(node: Node) -> void:
	for child: Node in node.get_children():
		_retile(child)
	var box := node as CSGBox3D
	if box == null or not (box.material in _materials.values()):
		return
	var m: StandardMaterial3D = box.material
	if m.albedo_texture == DOOR_TEX:
		return  # one door image per slab, never tiled
	var s: Vector3 = box.size
	var facing: int = Vector3.AXIS_Y
	if s.x <= s.y and s.x <= s.z:
		facing = Vector3.AXIS_X
	elif s.z <= s.y and s.z < s.x:
		facing = Vector3.AXIS_Z
	if facing == Vector3.AXIS_X and box.basis.is_equal_approx(Basis.IDENTITY):
		# Box ±X faces get their texture turned 90°. Turn the box a quarter and swap its
		# size instead, so an east/west wall shows ±Z faces, whose mapping is upright.
		box.basis = Basis(Vector3.UP, PI / 2.0)
		s = Vector3(s.z, s.y, s.x)
		box.size = s
		facing = Vector3.AXIS_Z
	var tile: Vector2 = FLOOR_TILE if m.albedo_texture == FLOOR_TEX else WALL_TILE
	box.material = _mat(m.albedo_texture, LevelGeometry.face_uv_scale(s, facing, tile), m.albedo_color)


# ── Bot route ─────────────────────────────────────────────────────────────────

## Writes the bot route: a round trip up the tower helix to the locked door and back,
## the map route, then down the Descent helix to the exit. The helix legs reuse Torch
## Keep's route points, moved to each stair copy.
func _save_route() -> void:
	var source: Resource = load(SOURCE_ROUTE)
	var source_pts: PackedVector3Array = source.get("points")
	var stair: Node3D = _source.get_node("ExitVault/SpiralStair")
	var stair_origin: Vector3 = (_source.get_node("ExitVault") as Node3D).transform * stair.position
	var top: int = _index_of(source_pts, stair_origin + Vector3(2.65, 0, 0))
	# Stair-relative points: the two before the top step (the landing approach), then
	# the helix down to the foot and out into the chamber.
	var approach: Array[Vector3] = []
	for i: int in [top - 2, top - 1]:
		approach.append(source_pts[i] - stair_origin)
	var helix: Array[Vector3] = []
	for i: int in range(top, source_pts.size()):
		helix.append(source_pts[i] - stair_origin)

	var pts := PackedVector3Array()
	var interact := PackedInt32Array()
	# Tower round trip: chamber → foot → up → landing → locked door → back down.
	var up: Array[Vector3] = helix.duplicate()
	up.reverse()
	var climb: Array[Vector3] = []
	for p: Vector3 in up:
		climb.append(p + TOWER_CENTRE)
	climb.append(approach[1] + TOWER_CENTRE)
	climb.append(approach[0] + TOWER_CENTRE)
	climb.append(Vector3(16.6, TOWER_CENTRE.y, 21.5))  # inside the LockedDoor area
	for p: Vector3 in climb:
		pts.append(p)
	climb.reverse()
	for p: Vector3 in climb.slice(1):
		pts.append(p)
	for entry: Variant in route_middle:
		if entry is Array:
			interact.append(pts.size())
			pts.append(entry[1])
		else:
			pts.append(entry)
	for p: Vector3 in approach:
		pts.append(p + DESCENT_CENTRE)
	for p: Vector3 in helix:
		pts.append(p + DESCENT_CENTRE)

	var route: Resource = source.duplicate()
	route.set("points", pts)
	route.set("interact_at", interact)
	var err: Error = ResourceSaver.save(route, OUT_ROUTE)
	if err != OK:
		Log.error("Builder", "route save failed: %s" % error_string(err))
		return
	Log.info("Builder", "Saved %s (%d points, interact at %s)" % [OUT_ROUTE, pts.size(), interact])


func _index_of(points: PackedVector3Array, target: Vector3) -> int:
	for i: int in points.size():
		if points[i].distance_to(target) < 0.01:
			return i
	Log.error("Builder", "route point %s not found" % target)
	return 0


# ── Ownership and saving ──────────────────────────────────────────────────────

## Moves a node kept from Torch Keep under the new root.
func _adopt(node: Node, new_parent: Node) -> void:
	node.owner = null  # re-claimed by _claim(); avoids an owner outside the new tree
	node.get_parent().remove_child(node)
	new_parent.add_child(node)


## A packed scene only saves nodes owned by its root. Claim every node that has no
## owner yet or still belongs to the Torch Keep source; nodes inside instanced
## sub-scenes (player, torches, enemies) keep their own owner.
func _claim(node: Node) -> void:
	for child: Node in node.get_children():
		if child.owner == null or child.owner == _source:
			child.owner = _root
		_claim(child)


## Resources copied from Torch Keep are sub-resources of torch_keep.tscn. A new scene
## can't reference another scene's sub-resources, so give each copied node its own.
func _localize_resources(node: Node) -> void:
	for prop: Dictionary in node.get_property_list():
		if prop["type"] != TYPE_OBJECT or not (prop["usage"] & PROPERTY_USAGE_STORAGE):
			continue
		var value: Variant = node.get(prop["name"])
		if value is Resource and (value as Resource).resource_path.contains("::"):
			node.set(prop["name"], _local_copy(value as Resource))
	for child: Node in node.get_children():
		if child.owner == _root:
			_localize_resources(child)


func _local_copy(res: Resource) -> Resource:
	var copy: Resource = res.duplicate(true)
	if copy is ArrayMesh:
		var mesh: ArrayMesh = copy
		for s: int in mesh.get_surface_count():
			var mat: Material = mesh.surface_get_material(s)
			if mat != null and mat.resource_path.contains("::"):
				mesh.surface_set_material(s, mat.duplicate(true))
	return copy


func _save() -> void:
	var packed := PackedScene.new()
	var err: Error = packed.pack(_root)
	if err != OK:
		Log.error("Builder", "pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT_SCENE)
	if err != OK:
		Log.error("Builder", "save failed: %s" % error_string(err))
		return
	Log.info("Builder", "Saved %s" % OUT_SCENE)
	_root.free()
