extends GutTest

## Checks that the trap debug scene is wired and shows every trap kind (ADR-0035).

const LEVEL := "res://scenes/levels/debug/debug_traps.tscn"
const RUN := "res://scenes/levels/debug/debug_traps_run.tscn"
const TRAP_DATA_DIR := "res://resources/traps"

var _level: Node


func before_each() -> void:
	_level = null
	if ResourceLoader.exists(LEVEL):
		_level = autofree((load(LEVEL) as PackedScene).instantiate())
	assert_not_null(_level, LEVEL)


func _plates() -> Array[Node]:
	if _level == null:
		return []
	return _level.find_children("*", "", true, false).filter(
		func(node: Node) -> bool: return node is PressurePlate)


func test_every_plate_is_linked() -> void:
	assert_gt(_plates().size(), 0)
	for plate: PressurePlate in _plates():
		assert_gt(plate.traps.size(), 0, String(plate.name))
		assert_false(plate.traps.has(null), String(plate.name))


func test_every_trap_kind_is_present() -> void:
	var shown: Dictionary[String, bool] = {}
	for plate: PressurePlate in _plates():
		for trap: Trap in plate.traps:
			shown[trap.data.resource_path] = true
	var kinds: int = 0
	for file: String in ResourceLoader.list_directory(TRAP_DATA_DIR):
		if file.ends_with(".tres"):
			kinds += 1
			assert_true(shown.has(TRAP_DATA_DIR.path_join(file)), "%s is missing" % file)
	assert_gt(kinds, 0)


func test_one_plate_fires_the_gauntlet() -> void:
	var found: bool = false
	for plate: PressurePlate in _plates():
		var blades: int = plate.traps.filter(func(t: Trap) -> bool: return t is SwingingBlade).size()
		var spikes: int = plate.traps.filter(func(t: Trap) -> bool: return t is SpikeTrap).size()
		found = found or (blades == 3 and spikes == 1)
	assert_true(found)


func test_has_an_enemy_and_a_potion() -> void:
	if _level == null:
		return
	var paths: Array = _level.get_children().map(func(n: Node) -> String: return n.scene_file_path)
	assert_has(paths, "res://scenes/enemies/enemy.tscn")
	assert_has(paths, "res://scenes/items/health_potion.tscn")


func test_run_scene_is_playable() -> void:
	assert_true(ResourceLoader.exists(RUN), RUN)
	if not ResourceLoader.exists(RUN):
		return
	var run: Node = autofree((load(RUN) as PackedScene).instantiate())
	for node_name: String in ["DebugTraps", "Player", "Hud", "GameOverOverlay", "WorldEnvironment"]:
		assert_not_null(run.get_node_or_null(node_name), node_name)
