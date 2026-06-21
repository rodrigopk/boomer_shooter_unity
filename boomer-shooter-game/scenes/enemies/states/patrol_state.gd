class_name PatrolState
extends State

## Non-combat behaviour (ADR-0024): pace between the two extremities of the patrol
## route the enemy probed at spawn, pausing patrol_pause_time at each before
## turning back. Like every non-combat state it watches for hostiles each frame
## and breaks off to combat the instant one is sighted.
##
## No navmesh — movement is a straight beeline toward the current extremity, which
## is safe because the route was carved by raycasts against world geometry.

## How close (metres) counts as "arrived" at an extremity.
const ARRIVAL_RADIUS: float = 0.6

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy

## Which extremity we're heading for. Persists across re-entries so the enemy
## alternates ends rather than always starting toward the same one.
var _heading_to_b: bool = true
var _pausing: bool = false
var _pause_accum: float = 0.0


func enter() -> void:
	_pausing = false
	_pause_accum = 0.0


func physics_update(delta: float) -> void:
	if enemy.data == null:
		machine.transition_to("idle")
		return

	# A sighted hostile always wins over patrolling.
	var hostile: Node3D = enemy.sense_hostile(delta)
	if hostile != null:
		enemy.acquire_target(hostile)
		machine.transition_to(enemy.combat_entry_state())
		return

	# Route can vanish if data changes; fall back to idle defensively.
	if not enemy.has_patrol_route():
		machine.transition_to("idle")
		return

	# Give way to neutral-faction neighbours before resuming the route.
	if enemy.apply_neutral_avoidance():
		return

	# Pausing at an extremity before turning back.
	if _pausing:
		enemy.stop_horizontal()
		_pause_accum += delta
		if _pause_accum >= enemy.data.patrol_pause_time:
			_pausing = false
			_pause_accum = 0.0
			_heading_to_b = not _heading_to_b
		return

	var dest: Vector3 = enemy.patrol_b() if _heading_to_b else enemy.patrol_a()
	var to_dest: Vector3 = dest - enemy.global_position
	to_dest.y = 0.0

	if to_dest.length() <= ARRIVAL_RADIUS:
		# Reached the extremity — pause here, then head for the other end.
		enemy.stop_horizontal()
		_pausing = true
		_pause_accum = 0.0
		return

	var dir: Vector3 = to_dest.normalized()
	enemy.velocity.x = dir.x * enemy.data.move_speed
	enemy.velocity.z = dir.z * enemy.data.move_speed
