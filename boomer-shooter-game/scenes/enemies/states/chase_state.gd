class_name ChaseState
extends State

## Melee behaviour: beeline toward the acquired target until close enough to
## orbit, then hand off to StrafeState. De-aggros to IdleState when the target is
## lost or stays out of detection range past the grace period (ADR-0024).

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target == null or enemy.data == null:
		machine.transition_to("idle")
		return

	var to_target: Vector3 = target.global_position - enemy.global_position
	var distance: float = to_target.length()

	# Stay engaged while in range; give up only after the grace period elapses.
	var in_range: bool = distance <= enemy.data.detection_range
	if not enemy.track_target(delta, in_range):
		machine.transition_to("idle")
		return

	# Close enough to start circling — switch to strafing (if tuned for it).
	if enemy.data.strafe_distance > 0.0 and distance <= enemy.data.strafe_distance:
		machine.transition_to("strafe")
		return

	var dir: Vector3 = to_target.normalized()
	enemy.velocity.x = dir.x * enemy.data.move_speed
	enemy.velocity.z = dir.z * enemy.data.move_speed
