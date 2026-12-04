class_name StrafeState
extends State

## Melee behaviour: orbit the player (circle-strafe) to dodge projectiles instead
## of beelining. Periodically reverses orbit direction so it is less predictable.
## After a random orbit_time_min..max it commits to an attack (MeleeAttackState),
## when the enemy is tuned for one (lunge_speed > 0).

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy
var _orbit_sign: int = 1
var _flip_accum: float = 0.0
var _orbit_accum: float = 0.0
var _orbit_time: float = 0.0


## Horizontal velocity tangent to the circle around the player (perpendicular to
## the player direction in the XZ plane), scaled by speed. orbit_sign (+1/-1)
## picks the orbit direction. Pure so it is unit-testable without a physics world.
static func tangential_velocity(from: Vector3, player_pos: Vector3, orbit_sign: int, speed: float) -> Vector3:
	var to_player: Vector3 = player_pos - from
	to_player.y = 0.0
	if to_player.length() < 0.0001:
		return Vector3.ZERO
	var dir: Vector3 = to_player.normalized()
	# Rotate the (horizontal) direction 90° to get the orbit tangent.
	var tangent: Vector3 = Vector3(-dir.z, 0.0, dir.x) * float(orbit_sign)
	return tangent * speed


func enter() -> void:
	_flip_accum = 0.0
	_orbit_accum = 0.0
	var d = enemy.data
	_orbit_time = randf_range(d.orbit_time_min, maxf(d.orbit_time_max, d.orbit_time_min)) if d != null else 0.0


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target == null or enemy.data == null:
		machine.transition_to("idle")
		return

	var to_player: Vector3 = target.global_position - enemy.global_position
	var distance: float = to_player.length()

	# Player escaped the orbit band (or detection) — resume chasing.
	if distance > enemy.data.detection_range or distance > enemy.data.strafe_distance * 1.3:
		machine.transition_to("chase")
		return

	# Orbited long enough — go in for the attack.
	if enemy.data.lunge_speed > 0.0:
		_orbit_accum += delta
		if _orbit_accum >= _orbit_time and enemy.melee_ready() and enemy.attack_slot_free(target):
			machine.transition_to("attack")
			return

	# Flip orbit direction on an interval to make the strafing harder to lead.
	if enemy.data.orbit_flip_interval > 0.0:
		_flip_accum += delta
		if _flip_accum >= enemy.data.orbit_flip_interval:
			_orbit_sign = -_orbit_sign
			_flip_accum = 0.0

	var speed: float = enemy.data.strafe_speed if enemy.data.strafe_speed > 0.0 else enemy.data.move_speed
	var v: Vector3 = tangential_velocity(enemy.global_position, target.global_position, _orbit_sign, speed)

	# Gentle radial correction so the enemy holds its orbit radius rather than
	# spiralling in or drifting out.
	var radial_dir: Vector3 = Vector3(to_player.x, 0.0, to_player.z).normalized()
	if distance > enemy.data.strafe_distance:
		v += radial_dir * speed * 0.4          # drift inward
	elif distance < enemy.data.strafe_distance * 0.8:
		v -= radial_dir * speed * 0.4          # back off

	enemy.velocity.x = v.x
	enemy.velocity.z = v.z
