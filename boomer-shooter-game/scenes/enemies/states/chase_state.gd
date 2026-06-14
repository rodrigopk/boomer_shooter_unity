class_name ChaseState
extends State

## Melee behaviour: beeline toward the player until close enough to orbit, then
## hand off to StrafeState. Idles when the player is out of detection range.

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy


func physics_update(_delta: float) -> void:
	var player: Node3D = enemy.get_player()
	if player == null or enemy.data == null:
		enemy.stop_horizontal()
		return

	var to_player: Vector3 = player.global_position - enemy.global_position
	var distance: float = to_player.length()

	if distance > enemy.data.detection_range:
		enemy.stop_horizontal()
		return

	# Close enough to start circling — switch to strafing (if tuned for it).
	if enemy.data.strafe_distance > 0.0 and distance <= enemy.data.strafe_distance:
		machine.transition_to("strafe")
		return

	var dir: Vector3 = to_player.normalized()
	enemy.velocity.x = dir.x * enemy.data.move_speed
	enemy.velocity.z = dir.z * enemy.data.move_speed
