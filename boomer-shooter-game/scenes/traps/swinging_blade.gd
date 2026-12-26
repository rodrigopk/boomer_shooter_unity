class_name SwingingBlade
extends Trap

## A crescent blade that swings from a ceiling pivot like a pendulum. It deploys from the
## ceiling at the start of a run and retracts on the final return, passing the centre
## twice per cycle throughout.

## How far the chain reaches down into the blade's crescent, in metres above its lowest point.
const CHAIN_ATTACH_HEIGHT: float = 0.45
## Fraction of a cycle spent emerging from the slit, before the first centre crossing.
const DEPLOY_FRACTION: float = 0.24

## Rotates about its local Z axis, with the blade hanging along −Y.
@export var pivot: Node3D
## The chain: one metre long along −Y, stretched to reach the blade.
@export var arm: Node3D
## Its origin is the blade's lowest point.
@export var blade: Node3D
## Distance from the pivot to the blade's lowest point, in metres.
@export var arm_length: float = 3.7
## Swing to each side. A negative angle deploys from the opposite wall.
@export var swing_angle_deg: float = 45.0


func _ready() -> void:
	if blade != null:
		blade.position.y = -arm_length
	if arm != null:
		arm.scale.y = maxf(arm_length - CHAIN_ATTACH_HEIGHT, 0.01)
	super()


## A pendulum's angle: a cosine, so it is slowest at each side and fastest at the centre.
static func swing_angle(time: float, cycle: float, max_angle: float) -> float:
	return max_angle * cos(TAU * time / cycle)


func _pose(time: float) -> void:
	if pivot == null:
		return
	pivot.visible = get_phase() == Phase.ACTIVE
	if not _has_valid_data():
		return
	pivot.rotation.z = swing_angle(time, data.cycle_duration, deg_to_rad(swing_angle_deg))
	# Use time within the whole run. A cycle boundary in the middle is a normal turn.
	var edge_time := minf(_elapsed, active_time(data) - _elapsed) if pivot.visible else 0.0
	var tucked := 1.0 - smoothstep(0.0, data.cycle_duration * DEPLOY_FRACTION, edge_time)
	# Move the whole assembly so the hit shape never gets ahead of the cutting edge.
	pivot.position.y = arm_length * tucked
	pivot.position.x = signf(swing_angle_deg) * 0.28 * tucked


func _strikes_per_cycle() -> int:
	return 2


## A strike starts as the blade turns round, when it may still be touching its last victim.
func _spares_touching() -> bool:
	return true
