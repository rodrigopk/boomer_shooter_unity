extends GutTest

## Structure checks for the generated Undercroft level (ADR-0033). They pin which nodes
## exist and how gameplay is wired, not exact layout values, so a layout tweak in the
## builder doesn't break them.

const SCENE_PATH := "res://scenes/levels/undercroft.tscn"
const GATE_LEVER_SCRIPT: Script = preload("res://scripts/gate_lever.gd")
const AREAS: Array[String] = ["TowerFoot", "TowerLanding", "Gatehouse", "LongGallery",
	"GreatHall", "Library", "FloodedCistern", "DrownedShrine", "OssuaryCrypt", "BoneChapel",
	"WardensCourt", "DescentLanding", "DescentStair"]

var _level: Node3D


func before_all() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed != null:
		_level = packed.instantiate() as Node3D


func after_all() -> void:
	if _level != null:
		_level.free()


func test_undercroft_scene_exists() -> void:
	assert_not_null(_level, "the builder saved %s" % SCENE_PATH)


func test_undercroft_has_every_area() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	for area: String in AREAS:
		assert_not_null(_level.get_node_or_null(area), "area %s exists" % area)


func test_undercroft_keeps_player_and_hud() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	assert_not_null(_level.get_node_or_null("Player"))
	assert_not_null(_level.get_node_or_null("Hud"))


func test_player_starts_in_tower_foot() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	var player: Node3D = _level.get_node("Player")
	# The Tower Foot chamber is 9×9 m, centred on map (12, 22).
	assert_between(player.position.x, 7.5, 16.5)
	assert_between(player.position.z, 17.5, 26.5)
	assert_between(player.position.y, 0.0, 1.0)


func test_no_resource_points_into_torch_keep() -> void:
	# Copied stair meshes must be embedded, not references into another scene's file.
	var text: String = FileAccess.get_file_as_string(SCENE_PATH)
	assert_false(text.contains("torch_keep.tscn::"), "no sub-resources borrowed from torch_keep.tscn")


func test_library_lever_opens_cistern_gate_only() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	var lever: Node = _level.get_node("Levers/LibraryLever")
	var gate: Node = _level.get_node("Gates/CisternGate")
	assert_eq(lever.get_script(), GATE_LEVER_SCRIPT)
	assert_eq(lever.gate, gate)
	assert_false(gate.follows_level_objective)


func test_chapel_lever_is_the_objective() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	var lever: Node = _level.get_node("Levers/ChapelLever")
	assert_true(lever is ObjectiveSwitch)
	assert_ne(lever.get_script(), GATE_LEVER_SCRIPT)
	assert_true(_level.get_node("Gates/SealGate").follows_level_objective)
	assert_true(_level.get_node("Gates/CryptShortcut").follows_level_objective)


func test_levers_have_their_gargoyle() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	for lever: String in ["Levers/LibraryLever", "Levers/ChapelLever"]:
		assert_not_null(_level.get_node(lever).chain_sprite, "%s has a chain sprite" % lever)


func test_gates_have_a_door_mesh() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	for gate: String in ["Gates/CisternGate", "Gates/SealGate", "Gates/CryptShortcut"]:
		assert_true(_level.get_node(gate) is Door, "%s is a Door" % gate)
		assert_not_null(_level.get_node(gate).door_mesh, "%s has a door mesh" % gate)


func test_locked_door_prompt_copy() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	var door: Node = _level.get_node("TowerLanding/LockedDoor")
	assert_true(door is LockedDoor)
	assert_eq(door.prompt, "The door is closed.")


func test_enemy_mix() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	var enemies: Array[Node] = _level.get_node("Enemies").get_children()
	var chasers: int = 0
	var casters: int = 0
	var archers: int = 0
	for enemy: Node in enemies:
		var path: String = enemy.data.resource_path
		if path.ends_with("melee_chaser.tres"):
			chasers += 1
		elif path.ends_with("ranged_caster.tres"):
			casters += 1
		elif path.ends_with("goblin_archer.tres"):
			archers += 1
	assert_eq(enemies.size(), 16)
	assert_eq(chasers, 8)
	assert_eq(casters, 6)
	assert_eq(archers, 2)


func test_one_trap_of_each_kind_is_linked_to_its_own_plate() -> void:
	var fired: Array[Trap] = []
	for plate: PressurePlate in _level.find_children("*", "", true, false).filter(
			func(n: Node) -> bool: return n is PressurePlate):
		assert_eq(plate.traps.size(), 1, String(plate.name))
		fired.append_array(plate.traps)
	assert_eq(fired.size(), 2)
	assert_eq(fired.filter(func(t: Trap) -> bool: return t is SpikeTrap).size(), 1)
	assert_eq(fired.filter(func(t: Trap) -> bool: return t is SwingingBlade).size(), 1)


func test_no_trap_near_the_start() -> void:
	# The Tower Foot, Gatehouse and Long Gallery all lie west of the Great Hall (x 37).
	var parts: Array[Node] = _level.find_children("*", "", true, false).filter(
		func(n: Node) -> bool: return n is Trap or n is PressurePlate)
	assert_eq(parts.size(), 4)
	for part: Node3D in parts:
		assert_gt(part.position.x, 37.0, String(part.name))


func test_level_exit_sits_in_descent_chamber() -> void:
	if _level == null:
		fail_test("scene missing")
		return
	var exit: Node3D = _level.get_node("DescentStair/LevelExit")
	assert_true(exit is LevelExit)
	var height: float = exit.global_transform.origin.y if exit.is_inside_tree() else _global_y(exit)
	assert_between(height - -9.6, 0.0, 1.5)


func _global_y(node: Node3D) -> float:
	var t: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent is Node3D:
		t = (parent as Node3D).transform * t
		parent = parent.get_parent()
	return t.origin.y
