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
