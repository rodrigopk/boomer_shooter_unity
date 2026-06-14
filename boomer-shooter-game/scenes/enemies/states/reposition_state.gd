class_name RepositionState
extends State

## Ranged behaviour: hold the preferred distance band and fire when the player is
## in range, the cooldown is ready, AND there is a clear line of sight. This is the
## ranged caster's default state; it flees to FleeState when shot.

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
			and enemy.has_line_of_sight_to(player.global_position):
		enemy.fire_at(player)
