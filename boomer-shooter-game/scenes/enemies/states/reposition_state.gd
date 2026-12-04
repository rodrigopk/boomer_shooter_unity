class_name RepositionState
extends State

## Ranged behaviour: hold the preferred distance band from the acquired target and
## fire when it is in range, the cooldown is ready, AND there is a clear line of
## sight. The ranged caster's combat default; it flees to FleeState when badly hurt
## and de-aggros to IdleState when the target is lost past the grace period (ADR-0024).
##
## Inside its band it side-steps (strafe_speed, flipping every orbit_flip_interval) so
## it is not a sitting target. Without line of sight it "peeks": it moves in whichever
## direction would regain a clear shot, instead of waiting behind cover.

## Sideways angles (radians) tried, relative to straight-at-the-target, when looking
## for a spot that regains line of sight.
const PEEK_ANGLES: Array[float] = [0.0, 0.9, -0.9, 1.6, -1.6]
## How far ahead to probe a candidate peek direction.
const PEEK_PROBE_DISTANCE: float = 2.5

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy
var _side_sign: int = 1
var _flip_accum: float = 0.0


func enter() -> void:
	_flip_accum = 0.0
	_side_sign = 1 if randf() < 0.5 else -1


func exit() -> void:
	enemy.cancel_ranged_aim()


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target == null or enemy.data == null:
		machine.transition_to("idle")
		return

	var data = enemy.data
	var to_player: Vector3 = target.global_position - enemy.global_position
	var distance: float = to_player.length()

	# Give up only after the target has been out of range for the grace period.
	if not enemy.track_target(delta, distance <= data.detection_range):
		machine.transition_to("idle")
		return

	var aim_at: Vector3 = enemy.body_center(target)
	var has_los: bool = enemy.has_line_of_sight_to(aim_at)
	var dir: Vector3 = Vector3(to_player.x, 0.0, to_player.z).normalized()
	var v: Vector3 = Vector3.ZERO
	if not has_los:
		v = _peek_direction(aim_at, dir) * data.move_speed
	elif distance > data.preferred_distance * 1.2:
		v = dir * data.move_speed
	elif distance < data.preferred_distance * 0.8:
		v = -dir * data.move_speed
	elif data.strafe_speed > 0.0:
		v = _sidestep(delta, enemy.global_position, target.global_position, data)
	enemy.velocity.x = v.x
	enemy.velocity.z = v.z

	# Losing the clear shot also lowers a raised wand.
	enemy.update_ranged_attack(target if distance <= data.attack_range and has_los else null, delta)


## Side-step velocity inside the distance band, flipping direction on an interval.
func _sidestep(delta: float, from: Vector3, target_pos: Vector3, data) -> Vector3:
	if data.orbit_flip_interval > 0.0:
		_flip_accum += delta
		if _flip_accum >= data.orbit_flip_interval:
			_flip_accum = 0.0
			_side_sign = -_side_sign
	return StrafeState.tangential_velocity(from, target_pos, _side_sign, data.strafe_speed)


## Direction that regains a clear shot: the first probe angle whose probe point sees
## the target; straight at the target when none does.
func _peek_direction(target_pos: Vector3, toward: Vector3) -> Vector3:
	var eye: Vector3 = enemy.global_position + Vector3(0.0, 0.8, 0.0)
	for angle in PEEK_ANGLES:
		var candidate: Vector3 = toward.rotated(Vector3.UP, angle * _side_sign)
		if enemy.los_clear(eye + candidate * PEEK_PROBE_DISTANCE, target_pos):
			return candidate
	return toward
