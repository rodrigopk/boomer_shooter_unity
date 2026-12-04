class_name FleeState
extends State

## Ranged behaviour: when shot, retreat from the player and actively try to break
## line-of-sight (duck behind geometry). Once it has stayed out of sight for
## flee_dwell_time, it resumes attacking (RepositionState). No navmesh required —
## it samples a few directions and prefers one that puts a wall between it and the
## player (ADR-0021).

## Candidate sideways angles (radians) tried in addition to straight-away, when
## looking for a direction that breaks line-of-sight.
const SIDESTEP_ANGLES: Array[float] = [0.0, 0.9, -0.9, 1.6, -1.6]
## How far ahead to probe a candidate direction when testing for cover.
const PROBE_DISTANCE: float = 2.5

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy
var _cover_accum: float = 0.0
var _flee_time: float = 0.0


## Horizontal velocity pointing straight away from the player at `speed`. Pure so
## it is unit-testable; the runtime adds cover-seeking on top (see _pick_direction).
static func flee_velocity(from: Vector3, player_pos: Vector3, speed: float) -> Vector3:
	var away: Vector3 = from - player_pos
	away.y = 0.0
	if away.length() < 0.0001:
		return Vector3.ZERO
	return away.normalized() * speed


func enter() -> void:
	_cover_accum = 0.0
	_flee_time = 0.0
	Log.info("Enemy", "%s fleeing for cover" % _enemy_name())


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target == null or enemy.data == null:
		# No one left to flee from — return to non-combat life.
		machine.transition_to("idle")
		return

	# Never hide for long: after flee_max_time, turn and fight again even if still seen.
	_flee_time += delta
	if enemy.data.flee_max_time > 0.0 and _flee_time >= enemy.data.flee_max_time:
		machine.transition_to("reposition")
		return

	var speed: float = enemy.data.flee_speed if enemy.data.flee_speed > 0.0 else enemy.data.move_speed
	var dir: Vector3 = _pick_direction(enemy.body_center(target))
	enemy.velocity.x = dir.x * speed
	enemy.velocity.z = dir.z * speed

	# Resume attacking only after we've been safely out of sight for a beat.
	if not enemy.has_line_of_sight_to(enemy.body_center(target)):
		_cover_accum += delta
		if _cover_accum >= enemy.data.flee_dwell_time:
			machine.transition_to("reposition")
	else:
		_cover_accum = 0.0


## Picks a horizontal flee direction: straight away from the player, but if a
## sideways angle would break line-of-sight (move behind cover), prefer that.
func _pick_direction(player_pos: Vector3) -> Vector3:
	var base: Vector3 = flee_velocity(enemy.global_position, player_pos, 1.0)
	if base == Vector3.ZERO:
		return Vector3.ZERO
	var eye: Vector3 = enemy.global_position + Vector3(0.0, 0.8, 0.0)
	for angle in SIDESTEP_ANGLES:
		var candidate: Vector3 = base.rotated(Vector3.UP, angle)
		var probe: Vector3 = eye + candidate * PROBE_DISTANCE
		# A candidate that has no clear shot back to the player heads toward cover.
		if not enemy.los_clear(probe, player_pos):
			return candidate
	return base


func _enemy_name() -> String:
	return enemy.data.display_name if enemy != null and enemy.data != null else "Enemy"
