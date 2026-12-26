extends GutTest

## Physics checks on the generated Undercroft (ADR-0033): the level is added to the tree
## and probed with world-layer rays, so they pin what a player meets, not node layout.

const SCENE_PATH := "res://scenes/levels/undercroft.tscn"
const WORLD_MASK: int = 1
const TOWER_CENTRE := Vector3(12, 9.6, 22)

var _level: Node3D


func before_all() -> void:
	_level = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	add_child(_level)
	for i: int in 4:
		await get_tree().physics_frame


func after_all() -> void:
	_level.queue_free()


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK))


## A point on the landing level at `radius` from the Tower stair's centre, at
## `degrees` (0 = east, +90 = south, as atan2(z, x) in world space).
func _around_tower(radius: float, degrees: float, height: float) -> Vector3:
	var a: float = deg_to_rad(degrees)
	return Vector3(TOWER_CENTRE.x + cos(a) * radius, TOWER_CENTRE.y + height, TOWER_CENTRE.z + sin(a) * radius)


func test_crypt_shortcut_has_no_gap_above_gate() -> void:
	# The gate is 3 m tall on the -1 floor; the wall above it must close the opening.
	for y: float in [2.3, 2.9]:
		var hit: Dictionary = _hit(Vector3(71, y, 47.5), Vector3(71, y, 44.5))
		assert_false(hit.is_empty(), "something blocks the shortcut doorway at y %.1f" % y)


func test_tower_well_is_not_a_drop_shaft() -> void:
	# Stepping into the stair's open centre must not fall the full 9.6 m to the chamber.
	var hit: Dictionary = _hit(TOWER_CENTRE + Vector3(0, 1.5, 0), Vector3(TOWER_CENTRE.x, -1, TOWER_CENTRE.z))
	assert_false(hit.is_empty())
	assert_gt(hit.get("position", Vector3.ZERO).y, TOWER_CENTRE.y - 1.0, "the well is capped near landing level")


func test_tower_landing_hole_is_railed() -> void:
	for degrees: float in [180.0, 270.0, 120.0, -60.0]:
		var hit: Dictionary = _hit(_around_tower(4.6, degrees, 0.6), _around_tower(3.2, degrees, 0.6))
		assert_false(hit.is_empty(), "a parapet guards the hole edge at %d°" % degrees)


func test_tower_landing_rail_leaves_the_top_step_open() -> void:
	# The player walks from the landing onto the top step across the rim at about 25°.
	var hit: Dictionary = _hit(_around_tower(4.6, 25.0, 0.6), _around_tower(3.2, 25.0, 0.6))
	assert_true(hit.is_empty(), "the way onto the stair is open")


# ── Traps (docs/plans/undercroft-traps.md) ────────────────────────────────────

func _nodes(matches: Callable) -> Array[Node]:
	return _level.find_children("*", "", true, false).filter(matches)


func _plates() -> Array[Node]:
	return _nodes(func(n: Node) -> bool: return n is PressurePlate)


## Whether a walker of `radius` going straight from `a` to `b` treads on `plate`.
func _treads_on(plate: PressurePlate, a: Vector3, b: Vector3, radius: float) -> bool:
	var steps: int = maxi(ceili(a.distance_to(b) / 0.05), 1)
	for i: int in steps + 1:
		var local: Vector3 = plate.to_local(a.lerp(b, float(i) / steps))
		if absf(local.x) < 0.5 + radius and absf(local.z) < 0.5 + radius and absf(local.y) < 1.5:
			return true
	return false


func test_plates_lie_flush_on_the_floor() -> void:
	assert_eq(_plates().size(), 2)
	for plate: PressurePlate in _plates():
		for corner: Vector3 in [Vector3(-0.45, 0, -0.45), Vector3(0.45, 0, -0.45),
				Vector3(-0.45, 0, 0.45), Vector3(0.45, 0, 0.45)]:
			var at: Vector3 = plate.to_global(corner)
			var hit: Dictionary = _hit(at + Vector3.UP, at + Vector3.DOWN)
			assert_almost_eq((hit.get("position", Vector3.INF) as Vector3).y, at.y, 0.02, String(plate.name))


func test_no_patrol_treads_on_a_plate() -> void:
	assert_eq(_plates().size(), 2)
	for enemy: Enemy in _nodes(func(n: Node) -> bool: return n is Enemy):
		if not enemy.has_patrol_route():
			continue
		for plate: PressurePlate in _plates():
			assert_false(_treads_on(plate, enemy.patrol_a(), enemy.patrol_b(), 0.4),
				"%s over %s" % [enemy.name, plate.name])


func test_bot_route_walks_around_the_plates() -> void:
	assert_eq(_plates().size(), 2)
	var points: PackedVector3Array = load("res://scenes/levels/undercroft_bot_route.tres").points
	for i: int in range(1, points.size()):
		for plate: PressurePlate in _plates():
			assert_false(_treads_on(plate, points[i - 1], points[i], 0.4),
				"leg %d over %s" % [i, plate.name])


func test_blade_has_slits_in_the_ceiling_and_wall() -> void:
	var blades: Array[Node] = _nodes(func(n: Node) -> bool: return n is SwingingBlade)
	assert_eq(blades.size(), 1)
	if blades.is_empty():
		return
	var blade := blades[0] as SwingingBlade
	# The blade deploys towards its local +X. Compare a ray into each slit with one beside it.
	for ray: Array in [[Vector3(1.7, -1, 0), Vector3(1.7, 1, 0)], [Vector3(2, -1.5, 0), Vector3(4, -1.5, 0)]]:
		var beside := Vector3(0, 0, 0.4)
		var from: Vector3 = blade.to_global(ray[0])
		var into_slit: Dictionary = _hit(from, blade.to_global(ray[1]))
		var into_stone: Dictionary = _hit(blade.to_global(ray[0] + beside), blade.to_global(ray[1] + beside))
		assert_false(into_stone.is_empty())
		if into_stone.is_empty():
			continue
		var stone: float = blade.to_global(ray[0] + beside).distance_to(into_stone["position"])
		var slit: float = from.distance_to(into_slit["position"]) if not into_slit.is_empty() else INF
		assert_gt(slit, stone + 0.1)
