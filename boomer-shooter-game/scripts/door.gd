class_name Door
extends Node3D
## A hinged door. open()/close() swing the leaf 90° about a vertical hinge at one of
## its back corners. The leaf stays visible and solid the whole time, because its CSG
## collision body follows the node's transform. So players, enemies, bolts and
## line-of-sight rays can't pass through it while closed, swinging or open.

enum HingeSide { LEFT, RIGHT }

const OPEN_ANGLE: float = PI / 2.0

## The door's visual/collision mesh (the CSGBox3D built in the editor). Assigned in
## the editor rather than looked up by name, so renaming the node can't silently
## break the door — see ADR-0019.
@export var door_mesh: Node3D
@export var follows_level_objective: bool = true
## Which edge of the leaf the hinge is on, seen from the approach side (+Z, local).
@export var hinge_side: HingeSide = HingeSide.LEFT
## Inward = the leaf swings toward local −Z, away from the approach side.
@export var swing_inward: bool = true
## Seconds for a full 0°→90° swing. 0 snaps instantly (used by tests). The default
## matches the length of the door-opening sound (~1.97 s), so the creak ends as the
## leaf settles.
@export var swing_duration: float = 2.0

var _open: bool = false
## Current swing progress in radians, 0 (closed) to OPEN_ANGLE (open), always ≥ 0.
## The direction sign is applied in _apply_angle.
var _angle: float = 0.0
var _closed_transform: Transform3D
var _has_closed_transform: bool = false
var _tween: Tween


func _ready() -> void:
	_cache_closed_transform()
	if follows_level_objective:
		EventBus.objective_activated.connect(open)
		EventBus.objective_deactivated.connect(close)


func open() -> void:
	if _open:
		return
	_open = true
	_swing_to(OPEN_ANGLE)
	EventBus.door_opened.emit(self)
	Log.info("Door", "Opened")


func close() -> void:
	if not _open:
		return
	_open = false
	_swing_to(0.0)
	Log.info("Door", "Closed")


func is_open() -> bool:
	return _open


## Rotates `closed` about a vertical axis through `hinge` (both in the parent's space)
## by `yaw` radians. A hinge is a pivot that sits off the leaf's centre, so we move it
## to the origin, rotate, and move it back.
static func swung_transform(closed: Transform3D, hinge: Vector3, yaw: float) -> Transform3D:
	var pivot := Transform3D(Basis.IDENTITY, hinge)
	var spin := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	return pivot * spin * pivot.affine_inverse() * closed


func _swing_to(target: float) -> void:
	if door_mesh == null:
		_angle = target
		return
	_cache_closed_transform()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	# Scale the time by how far the leaf has to travel, so a reversal mid-swing
	# turns back at the same speed instead of taking a full swing_duration.
	var duration: float = swing_duration * absf(target - _angle) / OPEN_ANGLE
	if duration <= 0.0 or not is_inside_tree():
		_apply_angle(target)
		return
	_tween = create_tween()
	# Step in physics frames so the collision body moves in step with physics.
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_apply_angle, _angle, target, duration)


func _apply_angle(angle: float) -> void:
	_angle = angle
	door_mesh.transform = swung_transform(_closed_transform, _hinge_point(), angle * _swing_sign())


## +1 or −1. A left hinge swinging inward turns the leaf's +X edge toward −Z, which is
## a positive yaw about +Y. Each mirror (right hinge, outward swing) flips the sign.
func _swing_sign() -> float:
	var sign_value: float = 1.0 if hinge_side == HingeSide.LEFT else -1.0
	return sign_value if swing_inward else -sign_value


## The hinge corner in the parent's space: the leaf's side edge on the hinge side, at
## the face the door swings toward. Pivoting there keeps the open leaf inside the
## doorway's width instead of clipping into the side wall.
func _hinge_point() -> Vector3:
	var size: Vector3 = Vector3.ZERO
	if "size" in door_mesh:
		size = door_mesh.get("size")
	var x: float = -size.x / 2.0 if hinge_side == HingeSide.LEFT else size.x / 2.0
	var z: float = -size.z / 2.0 if swing_inward else size.z / 2.0
	return _closed_transform * Vector3(x, 0.0, z)


func _cache_closed_transform() -> void:
	if _has_closed_transform or door_mesh == null:
		return
	_closed_transform = door_mesh.transform
	_has_closed_transform = true
