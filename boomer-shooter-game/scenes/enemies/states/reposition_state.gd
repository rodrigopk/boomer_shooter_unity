class_name RepositionState
extends State

## Ranged behaviour: hold the preferred distance band from the acquired target and
## fire when it is in range, the cooldown is ready, AND there is a clear line of
## sight. The ranged caster's combat default; it flees to FleeState when shot and
## de-aggros to IdleState when the target is lost past the grace period (ADR-0024).

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target == null or enemy.data == null:
		machine.transition_to("idle")
		return

	var to_player: Vector3 = target.global_position - enemy.global_position
	var distance: float = to_player.length()

	# Give up only after the target has been out of range for the grace period.
	if not enemy.track_target(delta, distance <= enemy.data.detection_range):
		machine.transition_to("idle")
		return

	var dir: Vector3 = to_player.normalized()
	# Keep preferred distance: advance if too far, back off if too close.
	if distance > enemy.data.preferred_distance * 1.2:
		enemy.velocity.x = dir.x * enemy.data.move_speed
		enemy.velocity.z = dir.z * enemy.data.move_speed
	elif distance < enemy.data.preferred_distance * 0.8:
		enemy.velocity.x = -dir.x * enemy.data.move_speed
		enemy.velocity.z = -dir.z * enemy.data.move_speed
	else:
		enemy.stop_horizontal()

	# Only fire with a clear shot — no wasting projectiles into walls.
	if distance <= enemy.data.attack_range \
			and enemy.ranged_cooldown_ready() \
			and enemy.has_line_of_sight_to(target.global_position):
		enemy.fire_at(target)
