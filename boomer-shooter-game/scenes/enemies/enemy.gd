class_name Enemy
extends CharacterBody3D

## Enemy data resource. Assign a resource from resources/enemies in the editor.
@export var data: EnemyData

## Default time between melee hits in seconds, when data.melee_cooldown is 0.
const MELEE_COOLDOWN: float = 1.0
## Sprite tint while winding up a melee attack — the "tell" the player can react to.
## Placeholder until there is wind-up art.
const TELEGRAPH_TINT: Color = Color(1.0, 0.9, 0.25)
## Brief red flash whenever the enemy takes damage, so a hit reads instantly.
const HIT_TINT: Color = Color(1.0, 0.3, 0.3)
const HIT_FLASH_TIME: float = 0.15
## How far ahead (m) to check for floor before stepping; stops enemies walking off ledges.
const LEDGE_PROBE_AHEAD: float = 0.8
const LEDGE_PROBE_DEPTH: float = 2.0
const SMALL_POTION := preload("res://scenes/items/health_potion.tscn")

## Collision mask for line-of-sight rays: layer 1 = world geometry (ADR-0010).
## Masking to world only means actors (player layer 2, enemies layer 3) never
## block sight — only walls do.
const WORLD_LAYER_MASK: int = 1

## Enemy cast layers (ADR-0010): occupy enemy_projectile(5), detect world(1)+player(2).
const ENEMY_CAST_LAYER: int = 16
const ENEMY_CAST_MASK: int = 3
## Enemy cone casts are a brief self-expiring burst (enemies don't hold a beam).
const ENEMY_CONE_LIFETIME: float = 0.4

## How often (seconds) perception rescans for hostiles. Throttled because the scan
## casts a line-of-sight ray per candidate; once a quarter-second is plenty for AI
## reactions and keeps the per-frame cost negligible (ADR-0024).
const PERCEPTION_INTERVAL: float = 0.25

## Grace period (seconds) an acquired target may stay out of range before the
## enemy gives up and returns to its non-combat life. Stops it flip-flopping when
## the target briefly ducks behind a corner.
const LOSE_TARGET_TIME: float = 4.0

## Patrol auto-probe (ADR-0024): horizontal directions whose +/- rays are measured
## to find the room's longest clear axis through the spawn point. Four axes
## (two cardinal, two diagonal) — their opposites are the "minus" probes.
const PATROL_PROBE_DIRECTIONS: Array[Vector3] = [
	Vector3(1.0, 0.0, 0.0),
	Vector3(0.0, 0.0, 1.0),
	Vector3(0.707, 0.0, 0.707),
	Vector3(0.707, 0.0, -0.707),
]
## How far to keep endpoints off the walls so the enemy paces inside the room
## rather than nose-to-wall.
const PATROL_WALL_MARGIN: float = 1.0
## Shortest axis worth patrolling; below this the enemy just idles in place.
const MIN_PATROL_LENGTH: float = 2.0

## How far a friendly-faction ally will rush to assist an engaged comrade (ADR-0024).
const ASSIST_RADIUS: float = 16.0
## How far an enemy looks for a friendly partner to socialize with.
const SOCIAL_SEEK_RADIUS: float = 12.0
## Neutral-faction members closer than this get gently pushed apart (ADR-0024).
const NEUTRAL_AVOID_RADIUS: float = 3.0
## The set of states in which an enemy is at peace (available to assist/socialize).
const NON_COMBAT_STATES: Array[String] = ["idle", "patrol", "socialize"]

@onready var _health: Health = $Health
@onready var _hitbox: Area3D = $Hitbox
@onready var _sprite: Sprite3D = get_node_or_null("Sprite3D") as Sprite3D

## Faction allegiance (ADR-0024), copied from `data` in _ready. -1 until set.
var faction: int = -1

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Fall-damage landing detection (ADR-0025), mirroring the player. Enemies don't jump,
# so they pass jump_velocity 0.0 and fall back to FallDamage.BASE_SAFE_SPEED.
var _was_on_floor: bool = true
var _fall_speed: float = 0.0

var _walk_frame: float = 0.0
var _melee_cooldown_remaining: float = 0.0
var _ranged_cooldown_remaining: float = 0.0
var _ranged_aim_target_id: int = 0
var _ranged_aim_elapsed: float = 0.0
var _ranged_release_elapsed: float = -1.0

## Sprite feedback state: winding up (yellow) and seconds left of the hit flash (red).
var _telegraph_on: bool = false
var _hit_flash_remaining: float = 0.0

## Seconds since spawn; the clock for flee gating (recent hits, flee cooldown).
var _clock: float = 0.0
## Times of recent hits from hostiles, for the "burst of hits" flee trigger.
var _hit_times: Array[float] = []
## When the last flee started (-INF = never).
var _last_flee_at: float = -INF
var _state_machine: StateMachine

## The actor this enemy is currently fighting (a hostile-faction node), or null
## when at peace. Combat states read it via get_target(); non-combat states leave
## it null until perception or an attack acquires one.
var _target: Node3D = null
var _lose_accum: float = 0.0

## Perception cache so states can ask every frame while we only rescan on an
## interval. _sensed is the last hostile found (or null).
var _perception_accum: float = 0.0
var _sensed: Node3D = null

## Name of the current state, tracked from state_changed so attack reactions can
## tell whether we're already in combat.
var _current_state_name: String = ""

## Patrol route — the two extremities found by the spawn-time axis probe, and
## whether the probe produced a route long enough to walk (ADR-0024).
var _patrol_a: Vector3 = Vector3.ZERO
var _patrol_b: Vector3 = Vector3.ZERO
var _has_patrol: bool = false


func _ready() -> void:
	if data != null:
		_health.max_health = data.max_health
		_health.current_health = data.max_health
		faction = data.faction
	_apply_sprite_texture()
	# Join the faction group so other actors' perception can enumerate us as a
	# candidate (ADR-0024).
	add_to_group(Factions.group_name(faction))
	_health.died.connect(_on_died)
	_health.damaged.connect(_on_damaged_flash)
	_hitbox.body_entered.connect(_on_hitbox_body_entered)
	# Friendly allies rush to assist when one of us engages (ADR-0024).
	EventBus.faction_engaged.connect(_on_faction_engaged)
	_probe_patrol_axis()
	_build_state_machine()


## Shows this enemy type's art. Every enemy type shares enemy.tscn, so the
## per-type billboard lives in EnemyData.sprite_texture rather than on the
## scene's Sprite3D; a type without one keeps the scene's placeholder.
func _apply_sprite_texture() -> void:
	if data == null or data.sprite_texture == null or _sprite == null:
		return
	_sprite.texture = data.sprite_texture


## Shows the current wind-up pose. Returns false if this enemy has no wind-up art.
func show_melee_windup(elapsed: float) -> bool:
	return data != null and _show_attack_frame(data.melee_attack_frames, &"windup", elapsed, 0, true)


## Updates the billboard from the start of the lunge. A negative time ends playback.
func show_melee_swing(elapsed: float) -> void:
	# The original attack clip starts with a ready pose. The lunge starts on frame one.
	if elapsed < 0.0 or data == null or not _show_attack_frame(
			data.melee_attack_frames, &"attack", elapsed, 1, false):
		_apply_sprite_texture()


func _show_attack_frame(frames: SpriteFrames, animation: StringName, elapsed: float,
		first_frame: int, hold_last: bool) -> bool:
	if _sprite == null or data == null or data.sprite_texture == null:
		return false
	if frames == null or not frames.has_animation(animation):
		return false
	var last_frame: int = frames.get_frame_count(animation) - 1
	var remaining: float = elapsed * frames.get_animation_speed(animation)
	for frame: int in range(first_frame, last_frame + 1):
		remaining -= frames.get_frame_duration(animation, frame)
		if remaining < 0.0 or (hold_last and frame == last_frame):
			_sprite.texture = frames.get_frame_texture(animation, frame)
			return true
	return false


## Builds the AI state machine for this enemy's archetype (ADR-0021, ADR-0024).
## Every enemy starts in IdleState (non-combat) and only enters its combat states
## when perception or an attack acquires a hostile target. Ranged enemies
## reposition-and-fire, fleeing to cover when badly hurt; melee enemies chase,
## circle-strafe, then wind up and lunge (MeleeAttackState).
func _build_state_machine() -> void:
	_state_machine = StateMachine.new()
	add_child(_state_machine)
	# Connect before start() so the initial state shows in the log too.
	_state_machine.state_changed.connect(_on_state_changed)

	# Non-combat states, shared by both archetypes.
	var idle := IdleState.new()
	idle.enemy = self
	_state_machine.add_state("idle", idle)
	var patrol := PatrolState.new()
	patrol.enemy = self
	_state_machine.add_state("patrol", patrol)
	var socialize := SocializeState.new()
	socialize.enemy = self
	_state_machine.add_state("socialize", socialize)

	if data != null and data.is_ranged():
		var reposition := RepositionState.new()
		reposition.enemy = self
		_state_machine.add_state("reposition", reposition)
		var flee := FleeState.new()
		flee.enemy = self
		_state_machine.add_state("flee", flee)
	else:
		var chase := ChaseState.new()
		chase.enemy = self
		_state_machine.add_state("chase", chase)
		var strafe := StrafeState.new()
		strafe.enemy = self
		_state_machine.add_state("strafe", strafe)
		var attack := MeleeAttackState.new()
		attack.enemy = self
		_state_machine.add_state("attack", attack)

	# Both archetypes react to being attacked by a hostile faction (ADR-0024).
	_health.damaged.connect(_on_attacked)
	_state_machine.start("idle")


## The state an enemy enters when it acquires a hostile target: ranged casters
## reposition-and-fire, melee chasers close in.
func combat_entry_state() -> String:
	return "reposition" if data != null and data.is_ranged() else "chase"


func _physics_process(delta: float) -> void:
	tick_cooldowns(delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
		# Sample fall speed now; move_and_slide() zeroes velocity.y on the landing hit.
		_fall_speed = -velocity.y

	if _state_machine != null:
		_state_machine.physics_update(delta)
	_guard_ledge()
	move_and_slide()
	# Actual travel keeps the feet still when a wall blocks the requested velocity.
	var travel := get_position_delta()
	_update_walk(Vector2(travel.x, travel.z).length() / delta if is_on_floor() else 0.0, delta)
	_contact_damage()

	# Fall damage on the airborne → grounded transition (ADR-0025). source = null so a
	# fall never reads as an attack (no false aggro); damage scales to this enemy's HP.
	if not _was_on_floor and is_on_floor():
		var dmg: int = FallDamage.damage_for_speed(_fall_speed, _health.max_health, 0.0)
		if dmg > 0:
			_health.take_damage(dmg)
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()


func _update_walk(speed: float, delta: float) -> void:
	if data == null or data.walk_frames == null or _sprite == null:
		return
	# A sidestepping archer can draw and a lunging orc can swing while moving.
	if _current_state_name == "attack" or _ranged_aim_target_id != 0 or _ranged_release_elapsed >= 0.0:
		return
	if speed < 0.05 or data.move_speed <= 0.0:
		_walk_frame = 0.0
		_apply_sprite_texture()
		return
	var frames := data.walk_frames
	var fps := frames.get_animation_speed(&"walk") * speed / data.move_speed
	_walk_frame = fmod(_walk_frame + delta * fps, frames.get_frame_count(&"walk"))
	_sprite.texture = frames.get_frame_texture(&"walk", int(_walk_frame))


## Advances attack cooldowns and the flee-gating clock. Split out of
## _physics_process so tests can step time without a physics frame.
func tick_cooldowns(delta: float) -> void:
	_clock += delta
	_melee_cooldown_remaining = maxf(_melee_cooldown_remaining - delta, 0.0)
	_ranged_cooldown_remaining = maxf(_ranged_cooldown_remaining - delta, 0.0)
	if _ranged_release_elapsed >= 0.0:
		_ranged_release_elapsed += delta
		_show_ranged_release()
	if _hit_flash_remaining > 0.0:
		_hit_flash_remaining = maxf(_hit_flash_remaining - delta, 0.0)
		if _hit_flash_remaining == 0.0:
			_apply_tint()


## Stops horizontal movement that would carry us off a ledge (open arena edges, pits).
## A real player avoids falling; enemies shouldn't strafe or flee into the void either.
func _guard_ledge() -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal.length() < 0.01 or not is_on_floor() or not is_inside_tree():
		return
	var probe: Vector3 = global_position + horizontal.normalized() * LEDGE_PROBE_AHEAD
	if los_clear(probe, probe + Vector3.DOWN * LEDGE_PROBE_DEPTH):
		stop_horizontal()


# ── Helpers used by the AI states ─────────────────────────────────────────────

## The player node, or null. Group-based discovery, per ADR-0019's scope note.
func get_player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


# ── Perception & targeting (ADR-0024) ─────────────────────────────────────────

## The current combat target if it is still alive and in the tree, else null.
## Combat states read this instead of get_player(); a null result means de-aggro.
func get_target() -> Node3D:
	if _target == null or not is_instance_valid(_target) or not _target.is_inside_tree():
		_target = null
		return null
	var target_health: Health = Health.of(_target)
	if target_health != null and target_health.is_dead():
		_target = null
		return null
	return _target


func acquire_target(node: Node3D) -> void:
	if node == null or node == _target:
		return
	_target = node
	_lose_accum = 0.0
	Log.info("Enemy", "%s acquired target %s" % [_display_name(), node.name])
	# Rally friendly allies onto the same target. Re-acquiring the same target is
	# guarded above, so this fires once per engagement, not every frame.
	EventBus.faction_engaged.emit(self, node)


func lose_target() -> void:
	_target = null
	_lose_accum = 0.0


## Combat states call this each frame with whether the target is currently in
## range. Returns false once the target has been out of range for LOSE_TARGET_TIME,
## meaning the state should de-aggro back to idle. Keeps pursuit sticky so a target
## that briefly slips out of range isn't instantly abandoned.
func track_target(delta: float, in_range: bool) -> bool:
	if in_range:
		_lose_accum = 0.0
		return true
	_lose_accum += delta
	if _lose_accum >= LOSE_TARGET_TIME:
		lose_target()
		return false
	return true


## Throttled perception: returns the nearest visible hostile, rescanning only
## every PERCEPTION_INTERVAL so non-combat states can poll it every frame cheaply.
func sense_hostile(delta: float) -> Node3D:
	_perception_accum += delta
	if _perception_accum >= PERCEPTION_INTERVAL or _sensed == null:
		_perception_accum = 0.0
		_sensed = find_nearest_hostile()
	return _sensed


## Scans every actor in a hostile faction's group and returns the nearest one
## within detection_range that we have a clear line of sight to (ADR-0024).
func find_nearest_hostile() -> Node3D:
	if data == null:
		return null
	var candidates: Array = []
	for f in Factions.Faction.values():
		if not Factions.is_hostile(faction, f):
			continue
		for node in get_tree().get_nodes_in_group(Factions.group_name(f)):
			var actor := node as Node3D
			if actor == null or actor == self:
				continue
			var actor_health: Health = Health.of(actor)
			var dead: bool = actor_health != null and actor_health.is_dead()
			candidates.append({
				"node": actor,
				"faction": f,
				"pos": actor.global_position,
				"has_los": has_line_of_sight_to(body_center(actor)),
				"dead": dead,
			})
	var index: int = select_target(faction, global_position, data.detection_range, candidates)
	return candidates[index]["node"] if index >= 0 else null


## Pure selection: from `candidates` (each {faction, pos, has_los, dead}), pick
## the index of the nearest HOSTILE, living, in-sight actor within `det_range`, or
## -1 if none. Pure so it is unit-testable without a physics world, mirroring the
## tangential_velocity / in_cone convention (ADR-0021).
static func select_target(self_faction: int, self_pos: Vector3, det_range: float, candidates: Array) -> int:
	var best: int = -1
	var best_dist: float = INF
	for i in candidates.size():
		var c: Dictionary = candidates[i]
		if c.get("dead", false):
			continue
		if not Factions.is_hostile(self_faction, c["faction"]):
			continue
		if not c.get("has_los", false):
			continue
		var dist: float = self_pos.distance_to(c["pos"])
		if dist > det_range:
			continue
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


# ── Patrol route (ADR-0024) ───────────────────────────────────────────────────

## True when the spawn probe found an axis long enough to pace.
func has_patrol_route() -> bool:
	return _has_patrol


func patrol_a() -> Vector3:
	return _patrol_a


func patrol_b() -> Vector3:
	return _patrol_b


## At spawn, measures the clear distance along each probe axis (both directions)
## and stores the longest one's extremities as the patrol route. No navmesh — just
## raycasts against world geometry, matching the LOS approach (ADR-0024). Disabled
## when patrol_axis_max_length is 0.
func _probe_patrol_axis() -> void:
	_has_patrol = false
	if data == null or data.patrol_axis_max_length <= 0.0:
		return
	var max_len: float = data.patrol_axis_max_length
	var candidates: Array = []
	for dir in PATROL_PROBE_DIRECTIONS:
		candidates.append({
			"dir": dir,
			"plus": _probe_distance(dir, max_len),
			"minus": _probe_distance(-dir, max_len),
		})
	var route: Dictionary = compute_patrol_endpoints(
		global_position, candidates, max_len, PATROL_WALL_MARGIN)
	_patrol_a = route["a"]
	_patrol_b = route["b"]
	_has_patrol = route["valid"]
	if _has_patrol:
		Log.info("Enemy", "%s patrol axis %.1fm" % [_display_name(), _patrol_a.distance_to(_patrol_b)])


## Clear distance from this enemy's eye along `dir` up to `max_dist`, stopping at
## world geometry. Returns max_dist when nothing is hit.
func _probe_distance(dir: Vector3, max_dist: float) -> float:
	var from: Vector3 = global_position + Vector3(0.0, 0.8, 0.0)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * max_dist)
	query.collision_mask = WORLD_LAYER_MASK
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return max_dist
	return from.distance_to(hit["position"])


## Picks the longest axis from `candidates` (each {dir, plus, minus}) and returns
## its two endpoints around `spawn`, pulled in by `margin` from the walls and
## capped so the whole path is at most `max_len`. Pure — unit-testable without a
## physics world (mirrors tangential_velocity / in_cone). `valid` is false when no
## axis is long enough to bother patrolling.
static func compute_patrol_endpoints(spawn: Vector3, candidates: Array, max_len: float, margin: float) -> Dictionary:
	var best: int = -1
	var best_total: float = 0.0
	for i in candidates.size():
		var total: float = candidates[i]["plus"] + candidates[i]["minus"]
		if total > best_total:
			best_total = total
			best = i
	if best < 0:
		return {"a": spawn, "b": spawn, "valid": false}
	var c: Dictionary = candidates[best]
	var half: float = max_len * 0.5
	var plus_len: float = clampf(c["plus"] - margin, 0.0, half)
	var minus_len: float = clampf(c["minus"] - margin, 0.0, half)
	var dir: Vector3 = c["dir"]
	return {
		"a": spawn + dir * plus_len,
		"b": spawn - dir * minus_len,
		"valid": (plus_len + minus_len) >= MIN_PATROL_LENGTH,
	}


# ── Social behaviour: assist, socialize, neutral-avoid (ADR-0024) ─────────────

## True when this enemy is at peace (a non-combat state, no current target) and so
## free to assist an ally or socialize.
func is_at_peace() -> bool:
	return _target == null and _current_state_name in NON_COMBAT_STATES


## Nearest friendly-faction member that is also at peace, within SOCIAL_SEEK_RADIUS,
## or null. Used by SocializeState to find someone to stand with.
func find_social_partner() -> Node3D:
	var best: Node3D = null
	var best_dist: float = SOCIAL_SEEK_RADIUS
	for node in get_tree().get_nodes_in_group(Factions.group_name(faction)):
		var actor := node as Node3D
		if actor == null or actor == self:
			continue
		# Duck-typed: only fellow enemies expose is_at_peace(); the player does not.
		if not actor.has_method("is_at_peace") or not actor.is_at_peace():
			continue
		var dist: float = global_position.distance_to(actor.global_position)
		if dist < best_dist:
			best_dist = dist
			best = actor
	return best


## Steering velocity that pushes this enemy away from nearby NEUTRAL-faction actors
## so the two factions don't crowd each other. Vector3.ZERO when nobody is close.
func neutral_avoid_velocity() -> Vector3:
	if data == null:
		return Vector3.ZERO
	var neighbours: Array[Vector3] = []
	for f in Factions.Faction.values():
		if not Factions.is_neutral(faction, f):
			continue
		for node in get_tree().get_nodes_in_group(Factions.group_name(f)):
			var actor := node as Node3D
			if actor != null and actor != self:
				neighbours.append(actor.global_position)
	return separation_velocity(global_position, neighbours, NEUTRAL_AVOID_RADIUS, data.move_speed)


## Applies neutral-avoidance for this frame. Returns true if it moved the enemy
## (so a non-combat state should yield the frame to it), false if nobody is close.
func apply_neutral_avoidance() -> bool:
	var v: Vector3 = neutral_avoid_velocity()
	if v == Vector3.ZERO:
		return false
	velocity.x = v.x
	velocity.z = v.z
	return true


## Separation steering: sum of pushes away from each neighbour within `radius`,
## weighted stronger the closer they are, normalized to `speed`. Pure — unit-
## testable without a physics world (mirrors the static-math convention, ADR-0021).
static func separation_velocity(self_pos: Vector3, neighbours: Array, radius: float, speed: float) -> Vector3:
	var push: Vector3 = Vector3.ZERO
	for pos in neighbours:
		var away: Vector3 = self_pos - pos
		away.y = 0.0
		var dist: float = away.length()
		if dist > 0.0001 and dist < radius:
			push += away.normalized() * (1.0 - dist / radius)
	if push.length() < 0.0001:
		return Vector3.ZERO
	return push.normalized() * speed


func stop_horizontal() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func ranged_cooldown_ready() -> bool:
	return _ranged_cooldown_remaining <= 0.0


## The middle of an actor's body: its CollisionShape3D's position when it has one, else
## its origin. The player's origin is at its feet (capsule offset 0.9 m up), so aiming or
## casting sight lines at global_position would target the floor (ADR-0019 convention:
## the child name is fixed by the actor scenes).
static func body_center(actor: Node3D) -> Vector3:
	var shape := actor.get_node_or_null("CollisionShape3D") as Node3D
	return shape.global_position if shape != null else actor.global_position


## True if no world geometry blocks the line from this enemy's "eye" to target_pos.
func has_line_of_sight_to(target_pos: Vector3) -> bool:
	return los_clear(global_position + Vector3(0.0, 0.8, 0.0), target_pos)


## True if a ray from `from` to `to` is not blocked by world geometry. Used for
## both LOS checks and flee cover-seeking. Areas and actors are ignored.
func los_clear(from: Vector3, to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = WORLD_LAYER_MASK
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	return space.intersect_ray(query).is_empty()


## Keep aiming only while the same target remains in range and visible.
func update_ranged_attack(target: Node3D, delta: float) -> void:
	if target == null or not ranged_cooldown_ready():
		cancel_ranged_aim()
		return
	var frames: SpriteFrames = data.ranged_attack_frames
	if frames != null:
		if _ranged_aim_target_id != target.get_instance_id():
			_ranged_aim_target_id = target.get_instance_id()
			_ranged_aim_elapsed = 0.0
			_ranged_release_elapsed = -1.0
		else:
			_ranged_aim_elapsed += delta
		# Archers draw over several frames. The caster aims on attack frame zero.
		if frames.has_animation(&"windup"):
			if _show_attack_frame(frames, &"windup", _ranged_aim_elapsed, 0, false):
				return
		else:
			var aim_duration := frames.get_frame_duration(&"attack", 0) / frames.get_animation_speed(&"attack")
			if _ranged_aim_elapsed < aim_duration:
				_sprite.texture = frames.get_frame_texture(&"attack", 0)
				return
		cancel_ranged_aim()
	fire_at(target)


func cancel_ranged_aim() -> void:
	if _ranged_aim_target_id != 0:
		_ranged_aim_target_id = 0
		_apply_sprite_texture()


func _show_ranged_release() -> void:
	var frames: SpriteFrames = data.ranged_attack_frames
	var first_frame := 0 if frames.has_animation(&"windup") else 1
	if _show_attack_frame(frames, &"attack", _ranged_release_elapsed, first_frame, false):
		return
	_ranged_release_elapsed = -1.0
	_apply_sprite_texture()


func fire_at(target: Node3D) -> void:
	# The bow grip sits at the body origin. Spells launch from the raised wand.
	var from := global_position
	if data.spell != null:
		from.y += 0.8
	var speed: float = data.spell.projectile_speed if data.spell != null else data.projectile_speed
	var target_vel: Vector3 = (target as CharacterBody3D).velocity if target is CharacterBody3D else Vector3.ZERO
	var direction: Vector3 = (aim_point(body_center(target), target_vel, from, speed, data.aim_lead) - from).normalized()
	if data.spell != null:
		# Same spells as the player, at baseline (Regular) damage — no quality, no drift.
		if not _cast_spell(data.spell, from, direction):
			return
	elif data.attack_projectile != null:
		# Physical projectiles use their own damage and collision settings.
		if Projectile.spawn(data.attack_projectile, from, direction,
				data.projectile_speed, data.damage, data.projectile_color, self) == null:
			return
	else:
		return
	_ranged_cooldown_remaining = data.attack_cooldown
	if data.ranged_attack_frames != null:
		_ranged_release_elapsed = 0.0
		_show_ranged_release()
	Log.info("Enemy", "%s fired at %s" % [data.display_name, target.name])
	EventBus.enemy_attacked.emit(self, "ranged")


## Where to aim at a target moving at `target_vel`: its position plus `lead` (0..1) of
## the distance it covers during the projectile's flight. Horizontal velocity only, so
## a jumping or falling target doesn't drag the aim into the floor. Pure — tested.
static func aim_point(target_pos: Vector3, target_vel: Vector3, from: Vector3,
		speed: float, lead: float) -> Vector3:
	if lead <= 0.0 or speed <= 0.0:
		return target_pos
	var flight: float = from.distance_to(target_pos) / speed
	return target_pos + Vector3(target_vel.x, 0.0, target_vel.z) * flight * lead


## Delivers a SpellData via the shared factories, picking projectile vs cone burst by
## cast_type. Enemy casts use the enemy collision layers (ADR-0010) and baseline damage.
func _cast_spell(spell: SpellData, from: Vector3, direction: Vector3) -> bool:
	if spell.cast_type == SpellData.CastType.CONE:
		return ConeArea.spawn(from, direction, spell.cone_range, spell.cone_angle_deg,
			spell.damage, spell.color, ENEMY_CONE_LIFETIME,
			ENEMY_CAST_LAYER, ENEMY_CAST_MASK, spell.cone_tick_interval, self,
			spell.enemy_death_frames, spell.cone_impact_frames, spell) != null
	# Override the player projectile's collision layers for enemy casts (ADR-0010).
	return Projectile.spawn(spell.projectile_scene, from, direction,
		spell.projectile_speed, spell.damage, spell.color, self,
		ENEMY_CAST_LAYER, ENEMY_CAST_MASK, spell.enemy_death_frames,
		spell.projectile_impact_frames, spell) != null


# ── Signal handlers ───────────────────────────────────────────────────────────

## Reaction to taking damage (ADR-0024). We aggro the attacker — but never our own
## or a friendly faction (no friendly fire turning allies hostile). Ranged casters
## break off to cover (FleeState) while keeping the new target; melee chasers
## engage if they were at peace.
func _on_attacked(_amount: int, source: Node) -> void:
	var source_faction: int = Factions.of(source)
	if source_faction == -1 or Factions.is_friendly(faction, source_faction):
		return
	acquire_target(source as Node3D)
	if data != null and data.is_ranged():
		_record_hit()
		var hp_frac: float = float(_health.current_health) / float(maxi(_health.max_health, 1))
		if _current_state_name != "flee" and should_flee(hp_frac, data.flee_health_fraction,
				_hit_times.size(), data.flee_hit_count, _clock - _last_flee_at, data.flee_cooldown):
			_last_flee_at = _clock
			_hit_times.clear()
			_state_machine.transition_to("flee")
		elif _current_state_name in NON_COMBAT_STATES:
			_state_machine.transition_to("reposition")
	elif _current_state_name in NON_COMBAT_STATES:
		_state_machine.transition_to("chase")


## Remembers this hit and forgets hits older than data.flee_hit_window.
func _record_hit() -> void:
	_hit_times.append(_clock)
	var window: float = data.flee_hit_window
	while not _hit_times.is_empty() and _clock - _hit_times[0] > window:
		_hit_times.pop_front()


## Pure flee decision for a caster that was just hit. Flees when its HP fraction is at
## or below `flee_hp_frac`, or after `burst_hits` hits in the recent window — but never
## sooner than `cooldown` seconds after the last flee. With no gating configured
## (both thresholds 0) it flees on every hit, the original behaviour.
static func should_flee(hp_frac: float, flee_hp_frac: float, recent_hits: int,
		burst_hits: int, since_last_flee: float, cooldown: float) -> bool:
	if since_last_flee < cooldown:
		return false
	if flee_hp_frac <= 0.0 and burst_hits <= 0:
		return true
	if flee_hp_frac > 0.0 and hp_frac <= flee_hp_frac:
		return true
	return burst_hits > 0 and recent_hits >= burst_hits


## A faction member engaged a target — if we're a friendly bystander at peace and
## the fight is close enough, we join in (ADR-0024). Guards against assisting our
## own engagement, hostiles' engagements, or while already busy.
func _on_faction_engaged(actor: Node, target: Node) -> void:
	if actor == self or target == null or not is_instance_valid(target):
		return
	if not is_at_peace():
		return
	if not Factions.is_friendly(faction, Factions.of(actor)):
		return
	# Only the player and enemies are valid targets; both are Node3D in the world.
	var target3d := target as Node3D
	if target3d == null:
		return
	if global_position.distance_to(target3d.global_position) > ASSIST_RADIUS:
		return
	acquire_target(target3d)
	_state_machine.transition_to(combat_entry_state())


func _on_state_changed(from_name: String, to_name: String) -> void:
	_current_state_name = to_name
	var name_str: String = data.display_name if data != null else "Enemy"
	Log.info("Enemy", "%s state: %s -> %s" % [name_str, from_name, to_name])
	EventBus.enemy_state_changed.emit(self, from_name, to_name)


## Name of the current AI state ("idle", "chase", ...). Read by debug telemetry.
func current_state_name() -> String:
	return _current_state_name


## "ranged" or "melee" — the archetype label used by telemetry and analysis.
func archetype() -> String:
	return "ranged" if data != null and data.is_ranged() else "melee"


## The Health component (for HP reads by telemetry/tests), per ADR-0018.
func health() -> Health:
	return _health


func _display_name() -> String:
	return data.display_name if data != null else "Enemy"


func _on_hitbox_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		melee_strike(body, false)


## Body contact keeps hurting on every cooldown while the player stays pressed against
## us — body_entered alone only fires once, on first touch.
func _contact_damage() -> void:
	if data == null or data.is_ranged() or _melee_cooldown_remaining > 0.0:
		return
	for body in _hitbox.get_overlapping_bodies():
		if body.is_in_group("player"):
			melee_strike(body, false)
			return


## True when this enemy may start an attack on `target`: fewer than
## data.max_simultaneous_attackers other enemies are already attacking it (ADR-0024
## faction groups are the roster). 0 = unlimited.
func attack_slot_free(target: Node3D) -> bool:
	if data == null or data.max_simultaneous_attackers <= 0:
		return true
	var attacking: int = 0
	for f in Factions.Faction.values():
		for node in get_tree().get_nodes_in_group(Factions.group_name(f)):
			if node == self or not node.has_method("current_state_name"):
				continue
			if node.current_state_name() == "attack" and node.get_target() == target:
				attacking += 1
	return attacking < data.max_simultaneous_attackers


## True when a melee hit could land now (melee archetype and off cooldown).
func melee_ready() -> bool:
	return data != null and not data.is_ranged() and _melee_cooldown_remaining <= 0.0


## Deals one melee hit to `target` if it is ready and (when `require_range`) the target
## is within data.melee_range. Returns true when the hit landed.
func melee_strike(target: Node3D, require_range: bool = true) -> bool:
	if target == null or not melee_ready():
		return false
	if require_range and global_position.distance_to(target.global_position) > data.melee_range:
		return false
	var target_health: Health = Health.of(target)
	if target_health == null:
		return false
	var previous_health: int = target_health.current_health
	target_health.take_damage(data.damage, self)
	if target_health.current_health < previous_health:
		EventBus.enemy_melee_hit.emit(target)
	_melee_cooldown_remaining = data.melee_cooldown if data.melee_cooldown > 0.0 else MELEE_COOLDOWN
	Log.info("Enemy", "%s hit %s for %d" % [data.display_name, target.name, data.damage])
	EventBus.enemy_attacked.emit(self, "melee")
	return true


## Fallback warning for melee enemies without a wind-up animation.
func set_telegraph(on: bool) -> void:
	_telegraph_on = on
	_apply_tint()


## Any damage (from anyone, falls included) flashes the sprite red for HIT_FLASH_TIME.
func _on_damaged_flash(_amount: int, _source: Node) -> void:
	_hit_flash_remaining = HIT_FLASH_TIME
	_apply_tint()


func _apply_tint() -> void:
	if _sprite != null:
		_sprite.modulate = tint_for(_hit_flash_remaining, _telegraph_on)


## Sprite tint for the current feedback state: the hit flash wins over the wind-up
## tell, which wins over the normal colour. Pure — unit-tested.
static func tint_for(hit_flash_remaining: float, telegraph_on: bool) -> Color:
	if hit_flash_remaining > 0.0:
		return HIT_TINT
	if telegraph_on:
		return TELEGRAPH_TINT
	return Color.WHITE


func _on_died() -> void:
	var name_str: String = data.display_name if data != null else "Unknown"
	Log.info("Enemy", "%s died" % name_str)
	_spawn_death_billboard()
	if data != null and data.small_potion_chance > 0.0 and data.drops_small_potion(randf()):
		_drop_small_potion()
	EventBus.enemy_died.emit(self)
	queue_free()


func _drop_small_potion() -> void:
	# The enemy's origin is at its waist. Find the floor even on ramps and stairs.
	var query := PhysicsRayQueryParameters3D.create(
		global_position, global_position + Vector3.DOWN * LEDGE_PROBE_DEPTH, WORLD_LAYER_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var vial := SMALL_POTION.instantiate() as Area3D
	vial.top_level = true
	vial.position = hit["position"]
	# A lethal overlap can happen while the physics server is processing contacts.
	# Add a sibling so the pickup survives the enemy and unloads with the level.
	get_parent().add_child.call_deferred(vial)


func _spawn_death_billboard() -> void:
	var frames: SpriteFrames = _health.death_frames
	var animation: StringName = &"death"
	if _sprite == null or frames == null or not frames.has_animation(animation):
		return
	if frames.get_frame_count(animation) == 0:
		return

	var billboard: AnimatedSprite3D
	if frames.has_animation(&"shatter") and frames.get_frame_count(&"shatter") > 0:
		billboard = preload("res://scenes/enemies/shatterable_death_sprite.gd").new()
	else:
		billboard = AnimatedSprite3D.new()
	billboard.sprite_frames = frames
	billboard.animation = animation
	billboard.autoplay = animation
	billboard.pixel_size = _sprite.pixel_size
	billboard.offset = _sprite.offset
	billboard.texture_filter = _sprite.texture_filter
	billboard.billboard = _sprite.billboard

	# A level-owned visual can outlive the enemy without keeping its AI or collider.
	# Defer insertion because a projectile can kill during a physics overlap callback.
	var level: Node = get_tree().current_scene
	if level == null:
		level = get_parent()
	billboard.top_level = true
	billboard.transform = _sprite.global_transform
	level.add_child.call_deferred(billboard)
