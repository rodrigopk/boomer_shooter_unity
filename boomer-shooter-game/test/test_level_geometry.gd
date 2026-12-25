extends GutTest

## Pure geometry helpers used by the level builder scripts (ADR-0033).

const Geo = preload("res://tools/levels/level_geometry.gd")


func _no_openings() -> Array[Vector3]:
	var none: Array[Vector3] = []
	return none


func _one(opening: Vector3) -> Array[Vector3]:
	var list: Array[Vector3] = [opening]
	return list


func test_wall_without_openings_is_one_segment() -> void:
	var segs: Array[Rect2] = Geo.wall_segments(10, 4, _no_openings())
	assert_eq(segs, [Rect2(0, 0, 10, 4)])


func test_centered_door_gives_two_sides_and_lintel() -> void:
	var segs: Array[Rect2] = Geo.wall_segments(10, 4, _one(Vector3(4, 6, 3)))
	assert_eq(segs.size(), 3)
	assert_has(segs, Rect2(0, 0, 4, 4))
	assert_has(segs, Rect2(6, 0, 4, 4))
	assert_has(segs, Rect2(4, 3, 2, 1))


func test_opening_at_wall_end_has_no_zero_width_piece() -> void:
	var segs: Array[Rect2] = Geo.wall_segments(10, 4, _one(Vector3(8, 10, 3)))
	for seg: Rect2 in segs:
		assert_gt(seg.size.x, 0.0, "no zero-width wall piece: %s" % seg)
	assert_has(segs, Rect2(0, 0, 8, 4))
	assert_has(segs, Rect2(8, 3, 2, 1))


func test_full_height_opening_has_no_lintel() -> void:
	var segs: Array[Rect2] = Geo.wall_segments(10, 4, _one(Vector3(4, 6, 4)))
	assert_eq(segs.size(), 2)


func test_two_openings_are_sorted_and_split_the_wall() -> void:
	var openings: Array[Vector3] = [Vector3(7, 8, 3), Vector3(2, 3, 3)]
	var segs: Array[Rect2] = Geo.wall_segments(10, 4, openings)
	assert_has(segs, Rect2(0, 0, 2, 4))
	assert_has(segs, Rect2(3, 0, 4, 4))
	assert_has(segs, Rect2(8, 0, 2, 4))
	assert_eq(segs.size(), 5, "three wall pieces plus two lintels")


func test_ramp_box_top_surface_meets_endpoints() -> void:
	var from := Vector3(0, 0, 0)
	var to := Vector3(0, 1.5, -4)
	var t: Transform3D = Geo.ramp_box(from, to, 2, 0.3)
	var size: Vector3 = Geo.ramp_size(from, to, 2, 0.3)
	assert_almost_eq(t * Vector3(0, size.y / 2, size.z / 2), from, Vector3.ONE * 0.01)
	assert_almost_eq(t * Vector3(0, size.y / 2, -size.z / 2), to, Vector3.ONE * 0.01)


func test_ramp_box_is_not_scaled() -> void:
	# CSG boxes with collision must not be non-uniformly scaled: size carries the extents.
	var t: Transform3D = Geo.ramp_box(Vector3(1, 0, 2), Vector3(5, 1, 2), 2, 0.3)
	assert_almost_eq(t.basis.get_scale(), Vector3.ONE, Vector3.ONE * 0.001)


func test_ramp_size_is_width_thickness_and_slope_length() -> void:
	var size: Vector3 = Geo.ramp_size(Vector3(0, 0, 0), Vector3(0, 3, -4), 2, 0.3)
	assert_almost_eq(size, Vector3(2, 0.3, 5), Vector3.ONE * 0.001)


func test_uv_scale_divides_by_tile() -> void:
	assert_eq(Geo.uv_scale(Vector2(12, 4), Vector2(2, 1.6)), Vector3(6, 2.5, 1))


# CSGBox3D maps UVs differently per face (probed in Godot 4.6): ±Z faces run u along x
# and v along y; ±X faces run u along y and v along z; ±Y faces run u along z and v along x.

func test_face_uv_scale_for_z_facing_wall() -> void:
	var uv: Vector3 = Geo.face_uv_scale(Vector3(12, 4, 0.45), Vector3.AXIS_Z, Vector2(2, 1.6))
	assert_almost_eq(uv, Vector3(6, 2.5, 1), Vector3.ONE * 0.001)


func test_face_uv_scale_for_x_facing_wall_swaps_axes() -> void:
	var uv: Vector3 = Geo.face_uv_scale(Vector3(0.45, 4, 12), Vector3.AXIS_X, Vector2(2, 1.6))
	assert_almost_eq(uv, Vector3(2.5, 6, 1), Vector3.ONE * 0.001)


func test_face_uv_scale_for_floor_runs_u_along_z() -> void:
	var uv: Vector3 = Geo.face_uv_scale(Vector3(20, 0.5, 10), Vector3.AXIS_Y, Vector2(2, 2))
	assert_almost_eq(uv, Vector3(5, 10, 1), Vector3.ONE * 0.001)
