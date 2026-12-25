class_name LevelGeometry
extends RefCounted
## Pure geometry helpers for the level builder scripts (ADR-0033). No nodes, no scene
## tree, so every rule here is unit-tested in test_level_geometry.gd.


## Splits a wall into the solid pieces around its openings (doorways, windows).
## `openings` holds Vector3(from, to, top): metres along the wall from its start, and the
## opening's top height above the floor. Returns rectangles in wall space, with x along
## the wall and y up: full-height pieces between openings, plus a lintel (the strip of
## wall over a doorway) above each opening shorter than the wall.
static func wall_segments(length: float, height: float, openings: Array[Vector3]) -> Array[Rect2]:
	var sorted: Array[Vector3] = openings.duplicate()
	sorted.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var segments: Array[Rect2] = []
	var cursor: float = 0.0
	for opening: Vector3 in sorted:
		var from: float = clampf(opening.x, 0.0, length)
		var to: float = clampf(opening.y, 0.0, length)
		if from > cursor:
			segments.append(Rect2(cursor, 0.0, from - cursor, height))
		if opening.z < height and to > from:
			segments.append(Rect2(from, opening.z, to - from, height - opening.z))
		cursor = maxf(cursor, to)
	if cursor < length:
		segments.append(Rect2(cursor, 0.0, length - cursor, height))
	return segments


## Places a ramp slab (a box of ramp_size()) so its top surface runs from `from` to
## `to`. Local -Z points up the slope towards `to`. The basis is a pure rotation:
## non-uniformly scaled CSG boxes stretch their textures and give the physics engine a
## scaled collision shape, so the extents live in the box's size instead.
static func ramp_box(from: Vector3, to: Vector3, width: float, thickness: float) -> Transform3D:
	var back: Vector3 = (from - to).normalized()
	var side: Vector3 = Vector3.UP.cross(back).normalized()
	var up: Vector3 = back.cross(side).normalized()
	var basis := Basis(side, up, back)
	var top_centre: Vector3 = (from + to) / 2.0
	return Transform3D(basis, top_centre - up * (thickness / 2.0))


## The box size for ramp_box(): width across, thickness, and the slope's length.
static func ramp_size(from: Vector3, to: Vector3, width: float, thickness: float) -> Vector3:
	return Vector3(width, thickness, from.distance_to(to))


## The material uv1_scale that tiles a texture every `tile` metres over a face of
## `face_size` metres. CSG box faces always get 0–1 UVs, so without this, a texture
## stretches to fill the face whatever its size.
static func uv_scale(face_size: Vector2, tile: Vector2) -> Vector3:
	return Vector3(face_size.x / tile.x, face_size.y / tile.y, 1.0)


## Like uv_scale(), but for a CSGBox3D of `size`, tiling the face pair that looks along
## `facing` (Vector3.AXIS_X/Y/Z). Godot's box maps each face pair to different axes
## (probed in 4.6): ±Z faces run u along x and v along y; ±X faces run u along y and v
## along z; ±Y faces run u along z and v along x. One material covers all six faces, so
## pick the pair the player mostly sees: the long faces of a wall, the top of a floor.
static func face_uv_scale(size: Vector3, facing: int, tile: Vector2) -> Vector3:
	match facing:
		Vector3.AXIS_X:
			return Vector3(size.y / tile.y, size.z / tile.x, 1.0)
		Vector3.AXIS_Y:
			return Vector3(size.z / tile.x, size.x / tile.y, 1.0)
		_:
			return Vector3(size.x / tile.x, size.y / tile.y, 1.0)
