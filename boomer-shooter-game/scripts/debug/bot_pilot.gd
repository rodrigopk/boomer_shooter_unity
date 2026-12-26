class_name BotPilot
extends Node

## Bot playtester (ADR-0030): plays the real Player through the same input actions a
## human uses (move, cast, pick a spell, interact) and turns the body/camera to aim, like
## mouse-look. A BotProfile sets human-like limits — reaction time, aim error, turn
## speed, field of view — so its results approximate a player of that skill.
##
## Only created by the bot match runner (scenes/debug/bot_match.tscn) when the game is
## launched with --bot; it never exists in normal play.
##
## Behaviour, each physics frame:
##   1. Perceive: enemies in view (field of view + range + line of sight), plus any enemy
##      that just hurt us, become "noticed"; after reaction_time they can be targeted.
##   2. Fight the chosen target: turn towards it (turn-rate limited, with aim noise),
##      fire when the crosshair is close enough, and side-step / back off.
##   3. Otherwise follow the level's BotRoute, pressing interact at the objective, and
##      in arenas hunt down the remaining enemies.

## Collision layer 1 = world geometry (ADR-0010); used for sight and wall checks.
const WORLD_MASK: int = 1
const EYE_HEIGHT: float = 1.6
## Enemies this close are noticed even outside the field of view (you hear them).
const HEAR_RADIUS: float = 3.0
const ARRIVE_RADIUS: float = 0.8
## Interact points need the player inside a small trigger box, so get closer.
const INTERACT_ARRIVE_RADIUS: float = 0.35
## How far from an interact point to look for the switch it operates.
const INTERACT_SEARCH_RADIUS: float = 2.5
## The deepest drop the bot steps down. Deeper floors (a pool, a balcony edge) are
## ledges: jump height is about 1 m, so the bot couldn't climb back to its route.
const MAX_SAFE_DROP: float = 1.2
## How far ahead, in metres, the bot looks for traps.
const TRAP_PROBE: float = 0.6
## How many waypoints ahead the bot looks when its current one is out of sight.
const REJOIN_LOOKAHEAD: int = 6
## Seconds between those checks (each costs a few raycasts).
const REJOIN_INTERVAL: float = 0.5
## Seconds an enemy stays noticed after it was last seen.
const FORGET_TIME: float = 3.0

var player: CharacterBody3D
var profile: BotProfile
var route: BotRoute
## Which spell the bot uses for the whole run: an index into the SpellBook.
var spell_index: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _camera: Camera3D
var _book: SpellBook
var _t: float = 0.0
var _held: Dictionary = {}

## enemy instance_id -> {"node", "noticed_at", "last_seen"}
var _aware: Dictionary = {}
var _target: Node3D = null

var _noise_yaw: float = 0.0
var _noise_pitch: float = 0.0
var _noise_goal_yaw: float = 0.0
var _noise_goal_pitch: float = 0.0
var _noise_timer: float = 0.0

var _strafe_sign: float = 1.0
var _strafe_timer: float = 0.0
var _click_timer: float = 0.0

## Every PressurePlate and Trap in the level.
var _traps: Array[Node] = []

var _wp_index: int = 0
var _objective_done: bool = false
var _interact_wait: float = 0.0
var _rejoin_timer: float = 0.0

var _stuck_check_pos: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0
var _unstick_time: float = 0.0
var _unstick_dir: Vector2 = Vector2.ZERO


func _ready() -> void:
	# Run before the player so the input we inject is seen on the same frame.
	process_physics_priority = -10
	_camera = player.get_node("Camera3D") as Camera3D
	_book = player.get_node("SpellBook") as SpellBook
	var health: Health = Health.of(player)
	if health != null:
		health.damaged.connect(_on_player_damaged)
	EventBus.objective_activated.connect(func() -> void: _objective_done = true)
	_stuck_check_pos = player.global_position
	_traps = get_tree().root.find_children("*", "", true, false).filter(
		func(node: Node) -> bool: return node is Trap or node is PressurePlate)


func _physics_process(delta: float) -> void:
	_t += delta
	if player == null or not is_instance_valid(player) or GameState.run_state != GameState.RunState.PLAYING:
		release_all()
		return
	_update_aim_noise(delta)
	_perceive()
	_target = _choose_target()
	_choose_spell()

	var move: Vector2 = Vector2.ZERO
	if _target != null:
		move = _fight(delta, _target)
	else:
		_set_action("cast_spell", false)
		move = _navigate(delta)
	move = _unstick(delta, move)
	move = _avoid_hazards(move)
	_apply_move(move)


## Releases every held action (on death/win so nothing stays pressed).
func release_all() -> void:
	for action in _held.keys():
		_set_action(action, false)


# ── pure maths (unit-tested) ──────────────────────────────────────────────────

## SpellBook index for a --spell= argument. Anything unrecognised means fire.
static func spell_slot(spell_name: String) -> int:
	return maxi(0, ["fire", "ice", "lightning"].find(spell_name))


## Body yaw (radians) that faces from `from` towards `to`. Godot looks down -Z.
static func yaw_to(from: Vector3, to: Vector3) -> float:
	var d: Vector3 = to - from
	return atan2(-d.x, -d.z)


## Camera pitch (radians) that looks from `from` at `to` (positive = up).
static func pitch_to(from: Vector3, to: Vector3) -> float:
	var d: Vector3 = to - from
	return atan2(d.y, Vector2(d.x, d.z).length())


## Moves angle `current` towards `desired` by at most `max_step`, the short way round.
static func step_angle(current: float, desired: float, max_step: float) -> float:
	var diff: float = wrapf(desired - current, -PI, PI)
	return wrapf(current + clampf(diff, -max_step, max_step), -PI, PI)


## Where to aim so a projectile of `speed` meets a target moving at `target_vel`
## (one-step approximation: lead by the current flight time).
static func lead_position(target_pos: Vector3, target_vel: Vector3, shooter: Vector3, speed: float) -> Vector3:
	if speed <= 0.0:
		return target_pos
	var flight: float = shooter.distance_to(target_pos) / speed
	return target_pos + target_vel * flight


## Converts a world-space horizontal direction to the player's move input
## (x = strafe right, y = back), for a body facing `yaw`.
static func world_to_input(world_dir: Vector3, yaw: float) -> Vector2:
	var local: Vector3 = world_dir.rotated(Vector3.UP, -yaw)
	return Vector2(local.x, local.z)


## True when `point` is within the horizontal field of view of a body at `from` facing `yaw`.
static func in_fov(from: Vector3, yaw: float, point: Vector3, fov_deg: float) -> bool:
	var d: Vector3 = point - from
	d.y = 0.0
	if d.length() < 0.001:
		return true
	var forward: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	return forward.angle_to(d.normalized()) <= deg_to_rad(fov_deg * 0.5)


# ── perception & targeting ────────────────────────────────────────────────────

func _enemies() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for f in Factions.Faction.values():
		if not Factions.is_hostile(player.faction, f):
			continue
		for node in get_tree().get_nodes_in_group(Factions.group_name(f)):
			var e := node as Node3D
			var h: Health = Health.of(e) if e != null else null
			if e != null and e.is_inside_tree() and (h == null or not h.is_dead()):
				out.append(e)
	return out


func _perceive() -> void:
	var eye: Vector3 = _eye()
	for e in _enemies():
		var dist: float = player.global_position.distance_to(e.global_position)
		if dist > profile.view_range:
			continue
		var visible: bool = dist <= HEAR_RADIUS \
				or in_fov(player.global_position, player.rotation.y, e.global_position, profile.fov_deg)
		if visible and _clear(eye, e.global_position):
			_notice(e)
	# Forget enemies that died or have not been seen for a while.
	for key in _aware.keys():
		var entry: Dictionary = _aware[key]
		if not is_instance_valid(entry["node"]) or _t - entry["last_seen"] > FORGET_TIME:
			_aware.erase(key)


func _notice(e: Node3D) -> void:
	var key: int = e.get_instance_id()
	if _aware.has(key):
		_aware[key]["last_seen"] = _t
	else:
		_aware[key] = {"node": e, "noticed_at": _t, "last_seen": _t}


## The enemy to fight: noticed for at least reaction_time and currently visible.
func _choose_target() -> Node3D:
	var eye: Vector3 = _eye()
	var best: Node3D = null
	var best_score: float = INF
	for entry in _aware.values():
		var e: Node3D = entry["node"]
		if not is_instance_valid(e) or _t - entry["noticed_at"] < profile.reaction_time:
			continue
		var h: Health = Health.of(e)
		if h != null and h.is_dead():
			continue
		if not _clear(eye, e.global_position):
			continue
		var score: float = player.global_position.distance_to(e.global_position)
		if profile.prioritize_melee and e.has_method("archetype") and e.archetype() == "melee":
			score -= 6.0
		# Stick with the current target unless another is clearly better.
		if e == _target:
			score -= 2.0
		if score < best_score:
			best_score = score
			best = e
	return best


func _on_player_damaged(_amount: int, source: Node) -> void:
	# Getting hit makes you notice the attacker even if it is behind you.
	var e := source as Node3D
	if e != null and is_instance_valid(e) and e != player:
		_notice(e)


# ── fighting ──────────────────────────────────────────────────────────────────

func _fight(delta: float, target: Node3D) -> Vector2:
	var active: SpellProgress = _book.active()
	var spell: SpellData = active.spell if active != null else null
	var aim_point: Vector3 = target.global_position + Vector3(0.0, 0.2, 0.0)
	if profile.lead_targets and spell != null and spell.cast_type == SpellData.CastType.PROJECTILE:
		var tv: Vector3 = (target as CharacterBody3D).velocity if target is CharacterBody3D else Vector3.ZERO
		aim_point = lead_position(aim_point, tv, _eye(), spell.projectile_speed)
	# Crosshair on the target for every spell, cone included — as a player aims.
	var aim_err: float = _aim_towards(delta, aim_point)

	var dist: float = player.global_position.distance_to(target.global_position)
	var can_fire: bool = spell != null and aim_err <= deg_to_rad(profile.fire_tolerance_deg)
	if spell != null and spell.cast_type == SpellData.CastType.CONE:
		_set_action("cast_spell", can_fire and dist <= spell.cone_range * 0.9)
	else:
		_click_timer -= delta
		if _held.get("cast_spell", false):
			_set_action("cast_spell", false)
		elif can_fire and dist <= profile.view_range and _click_timer <= 0.0:
			_set_action("cast_spell", true)
			_click_timer = 1.0 / profile.clicks_per_second
	return _combat_move(delta, target, dist, spell)


## World-space movement while fighting, returned as move input.
func _combat_move(delta: float, target: Node3D, dist: float, spell: SpellData) -> Vector2:
	var to_t: Vector3 = target.global_position - player.global_position
	to_t.y = 0.0
	var toward: Vector3 = to_t.normalized()
	var side: Vector3 = Vector3(-toward.z, 0.0, toward.x)
	var world: Vector3 = Vector3.ZERO

	if profile.strafe_while_shooting:
		_strafe_timer -= delta
		if _strafe_timer <= 0.0:
			_strafe_sign = -_strafe_sign
			_strafe_timer = rng.randf_range(profile.strafe_flip_min, profile.strafe_flip_max)
		world += side * _strafe_sign

	var nearest_melee: float = _nearest_melee_distance()
	var wants_close: bool = spell != null and spell.cast_type == SpellData.CastType.CONE
	if profile.melee_keep_distance > 0.0 and nearest_melee < profile.melee_keep_distance and not wants_close:
		world -= toward  # back off from a chaser
	elif wants_close and dist > (spell.cone_range * 0.7):
		world += toward  # cone spell: close in
	elif dist > 14.0:
		world += toward  # out of comfortable range: advance

	if world.length() < 0.01:
		return Vector2.ZERO
	world = world.normalized()
	# Don't back or strafe into walls: flip the strafe or drop that component.
	if not _clear(player.global_position + Vector3(0, 0.9, 0), player.global_position + Vector3(0, 0.9, 0) + world * 1.2):
		_strafe_sign = -_strafe_sign
		world = (side * _strafe_sign + toward * 0.3).normalized()
	return world_to_input(world, player.rotation.y)


func _nearest_melee_distance() -> float:
	var best: float = INF
	for entry in _aware.values():
		var e: Node3D = entry["node"]
		if is_instance_valid(e) and e.has_method("archetype") and e.archetype() == "melee":
			best = minf(best, player.global_position.distance_to(e.global_position))
	return best


## Turns body (yaw) and camera (pitch) towards `point`, limited by turn rate, with the
## profile's aim noise. Returns the remaining angular error to the true point.
func _aim_towards(delta: float, point: Vector3) -> float:
	var eye: Vector3 = _eye()
	var true_yaw: float = yaw_to(eye, point)
	var true_pitch: float = pitch_to(eye, point)
	var step: float = deg_to_rad(profile.turn_rate_deg) * delta
	player.rotation.y = step_angle(player.rotation.y, true_yaw + _noise_yaw, step)
	_camera.rotation.x = clampf(step_angle(_camera.rotation.x, true_pitch + _noise_pitch, step),
		deg_to_rad(-85.0), deg_to_rad(85.0))
	var yaw_err: float = absf(wrapf(player.rotation.y - true_yaw, -PI, PI))
	var pitch_err: float = absf(_camera.rotation.x - true_pitch)
	return maxf(yaw_err, pitch_err)


func _update_aim_noise(delta: float) -> void:
	_noise_timer -= delta
	if _noise_timer <= 0.0:
		_noise_timer = profile.aim_noise_interval
		var sd: float = deg_to_rad(profile.aim_error_deg)
		_noise_goal_yaw = rng.randfn(0.0, sd)
		_noise_goal_pitch = rng.randfn(0.0, sd * 0.5)
	# Drift smoothly towards the new error so aim wobbles rather than teleports.
	var k: float = clampf(delta / maxf(profile.aim_noise_interval, 0.01) * 2.0, 0.0, 1.0)
	_noise_yaw = lerpf(_noise_yaw, _noise_goal_yaw, k)
	_noise_pitch = lerpf(_noise_pitch, _noise_goal_pitch, k)


## Presses the number key for the bot's spell until that spell is active.
func _choose_spell() -> void:
	var action: String = SpellBook.SELECT_ACTION % (spell_index + 1)
	_set_action(action, _book.active_index() != spell_index and not _held.get(action, false))


# ── navigation ────────────────────────────────────────────────────────────────

func _navigate(delta: float) -> Vector2:
	var dest: Vector3
	var have_dest: bool = false
	if route != null and _wp_index < route.points.size():
		dest = route.points[_wp_index]
		have_dest = true
	elif route != null and route.win_by_clearing_enemies:
		# Arena: walk towards the nearest remaining enemy (a player would go looking).
		var best: float = INF
		for e in _enemies():
			var d: float = player.global_position.distance_to(e.global_position)
			if d < best:
				best = d
				dest = e.global_position
				have_dest = true
	if not have_dest:
		return Vector2.ZERO
	if route != null and _wp_index < route.points.size():
		_rejoin_timer -= delta
		if _rejoin_timer <= 0.0:
			_rejoin_timer = REJOIN_INTERVAL
			_wp_index = rejoin_index(_wp_index, route.points.size(), route.interact_at, _waypoint_visible)
			dest = route.points[_wp_index]

	var flat: Vector3 = dest - player.global_position
	flat.y = 0.0
	var arrive: float = INTERACT_ARRIVE_RADIUS if route != null and route.interact_at.has(_wp_index) else ARRIVE_RADIUS
	if route != null and _wp_index < route.points.size() and flat.length() <= arrive:
		if route.interact_at.has(_wp_index) and not _interaction_done(dest):
			_interact_wait -= delta
			if _interact_wait <= 0.0:
				# Press once, then give the switch time to respond before retrying.
				_set_action("interact", true)
				_interact_wait = 2.5
			else:
				_set_action("interact", false)
			return Vector2.ZERO
		_set_action("interact", false)
		_wp_index += 1
		return Vector2.ZERO

	# Look where we're going (level gaze), then walk forward once roughly facing it.
	var look: Vector3 = Vector3(dest.x, _eye().y, dest.z)
	var err: float = _aim_towards(delta, look)
	if err > deg_to_rad(50.0):
		return Vector2.ZERO
	return world_to_input(flat.normalized(), player.rotation.y)


## The waypoint to head for. A fight can drag the bot off its route (into a side
## room), leaving the current waypoint behind a wall: then the first visible one of
## the next few is the way back. Never skips past an interact point (a lever to pull).
static func rejoin_index(current: int, count: int, interact_at: PackedInt32Array, is_visible: Callable) -> int:
	if interact_at.has(current) or is_visible.call(current):
		return current
	for i: int in range(current + 1, mini(count, current + 1 + REJOIN_LOOKAHEAD)):
		if is_visible.call(i):
			return i
		if interact_at.has(i):
			break
	return current


## True if route point `i` is about level with the bot and in a clear straight line.
## The height check stops it from jumping to another turn of a spiral stair.
func _waypoint_visible(i: int) -> bool:
	var p: Vector3 = route.points[i]
	var feet: Vector3 = player.global_position
	if absf(p.y - feet.y) > 1.0:
		return false
	var from: Vector3 = feet + Vector3(0.0, 1.0, 0.0)
	return _clear(from, Vector3(p.x, from.y, p.z))


## Never walk off a ledge (arenas have open edges, the Undercroft has a pool) or into a
## trap: if there is no floor within MAX_SAFE_DROP, or a live plate or running trap, just
## ahead in the chosen direction, try nearby
## directions, else stand still.
func _avoid_hazards(move: Vector2) -> Vector2:
	if move.length() < 0.05:
		return move
	var yaw: float = player.rotation.y
	var world: Vector3 = Vector3(move.x, 0.0, move.y).rotated(Vector3.UP, yaw).normalized()
	for angle in [0.0, 0.8, -0.8, 1.6, -1.6, PI]:
		var dir: Vector3 = world.rotated(Vector3.UP, angle)
		if _floor_ahead(dir) and not _trap_ahead(dir):
			return world_to_input(dir, yaw) * move.length()
	return Vector2.ZERO


func _floor_ahead(dir: Vector3) -> bool:
	var probe: Vector3 = player.global_position + dir * 1.2 + Vector3(0.0, 0.5, 0.0)
	return not _clear(probe, probe + Vector3(0.0, -(0.5 + MAX_SAFE_DROP), 0.0))


## True if stepping down `drop` metres leaves the bot somewhere it can walk back from.
static func is_safe_drop(drop: float) -> bool:
	return drop <= MAX_SAFE_DROP


## True once the switch at an interact point is on. Uses the nearest ObjectiveSwitch
## (gate levers included) so levels with several levers advance lever by lever; falls
## back to the level objective signal when no switch is near the point.
func _interaction_done(point: Vector3) -> bool:
	var switches: Array[Node] = get_tree().root.find_children("*", "ObjectiveSwitch", true, false)
	var sw: Node = nearest_switch(switches, point, INTERACT_SEARCH_RADIUS)
	if sw == null:
		return _objective_done
	return sw.is_activated()


## The switch in `switches` nearest to `point` within `radius` (horizontal), or null.
static func nearest_switch(switches: Array[Node], point: Vector3, radius: float) -> Node:
	var best: Node = null
	var best_dist: float = radius
	for node in switches:
		var sw := node as Node3D
		if sw == null:
			continue
		var d: Vector2 = Vector2(sw.global_position.x - point.x, sw.global_position.z - point.z)
		if d.length() <= best_dist:
			best_dist = d.length()
			best = sw
	return best


## True if walking `dir` enters a trap zone, as a player who has spotted the trap avoids.
func _trap_ahead(dir: Vector3) -> bool:
	for node: Node3D in _traps:
		if not is_instance_valid(node):
			continue
		var half: Vector2 = trap_zone(node)
		var here: Vector3 = node.to_local(player.global_position)
		if steps_into(here, node.to_local(player.global_position + dir * TRAP_PROBE), half):
			return true
	return false


## True when a step ends inside a zone it started outside of, both in the zone's own
## space. A bot already inside may move freely, so it can always walk out.
static func steps_into(from: Vector3, to: Vector3, half: Vector2) -> bool:
	return _in_zone(to, half) and not _in_zone(from, half)


static func _in_zone(local: Vector3, half: Vector2) -> bool:
	# A swinging blade's origin is on the ceiling, so allow for a full storey of height.
	return absf(local.x) < half.x and absf(local.z) < half.y and local.y > -4.5 and local.y < 1.5


## Half the size (x, z) of the floor to stay off around a plate or trap, body included.
## Zero while it is harmless: a sunk plate, or a trap that isn't running.
static func trap_zone(node: Node3D) -> Vector2:
	if node is PressurePlate:
		return Vector2.ZERO if (node as PressurePlate).is_sunk() else Vector2(0.95, 0.95)
	if node is Trap and (node as Trap).get_phase() == Trap.Phase.ACTIVE:
		return Vector2(3.5, 0.6) if node is SwingingBlade else Vector2(1.45, 1.45)
	return Vector2.ZERO


## If the bot has barely moved for a while despite trying to, side-step randomly.
func _unstick(delta: float, move: Vector2) -> Vector2:
	if _unstick_time > 0.0:
		_unstick_time -= delta
		return _unstick_dir
	_stuck_timer += delta
	if _stuck_timer >= 2.0:
		var moved: float = player.global_position.distance_to(_stuck_check_pos)
		_stuck_check_pos = player.global_position
		_stuck_timer = 0.0
		if move.length() > 0.1 and moved < 0.5:
			_unstick_time = 0.6
			_unstick_dir = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
			return _unstick_dir
	return move


# ── input injection ───────────────────────────────────────────────────────────

func _apply_move(move: Vector2) -> void:
	_set_strength("move_right", maxf(move.x, 0.0))
	_set_strength("move_left", maxf(-move.x, 0.0))
	_set_strength("move_back", maxf(move.y, 0.0))
	_set_strength("move_forward", maxf(-move.y, 0.0))


func _set_strength(action: StringName, strength: float) -> void:
	var pressed: bool = strength > 0.05
	if pressed:
		# Analog strength, like a gamepad stick; the player normalizes the vector anyway.
		Input.action_press(action, clampf(strength, 0.0, 1.0))
		_held[action] = true
	elif _held.get(action, false):
		Input.action_release(action)
		_held[action] = false


## Presses/releases a button action as a real input event so _unhandled_input handlers
## (fire, interact, draw) see it exactly as they would a key press.
func _set_action(action: StringName, pressed: bool) -> void:
	if _held.get(action, false) == pressed:
		return
	_held[action] = pressed
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)


func _eye() -> Vector3:
	return player.global_position + Vector3(0.0, EYE_HEIGHT, 0.0)


func _clear(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = WORLD_MASK
	q.collide_with_areas = false
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
