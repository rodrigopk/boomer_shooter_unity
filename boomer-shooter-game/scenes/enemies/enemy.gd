class_name Enemy
extends CharacterBody3D

## Enemy data resource. Assign melee_chaser.tres or ranged_caster.tres in the editor.
@export var data: EnemyData

## Time between melee hits in seconds.
const MELEE_COOLDOWN: float = 1.0

## Collision mask for line-of-sight rays: layer 1 = world geometry (ADR-0010).
## Masking to world only means actors (player layer 2, enemies layer 3) never
## block sight — only walls do.
const WORLD_LAYER_MASK: int = 1

## Enemy cast layers (ADR-0010): occupy enemy_projectile(5), detect world(1)+player(2).
const ENEMY_CAST_LAYER: int = 16
const ENEMY_CAST_MASK: int = 3
## Enemy cone casts are a brief self-expiring burst (enemies don't hold a beam).
const ENEMY_CONE_LIFETIME: float = 0.4

@onready var _health: Health = $Health
@onready var _hitbox: Area3D = $Hitbox

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _melee_cooldown_remaining: float = 0.0
var _ranged_cooldown_remaining: float = 0.0
var _state_machine: StateMachine


func _ready() -> void:
	if data != null:
		_health.max_health = data.max_health
		_health.current_health = data.max_health
	_health.died.connect(_on_died)
	_hitbox.body_entered.connect(_on_hitbox_body_entered)
	_build_state_machine()


## Builds the AI state machine for this enemy's archetype (ADR-0021). Ranged
## enemies (those with a projectile) reposition-and-fire, fleeing to cover when
## hit; melee enemies chase then circle-strafe.
func _build_state_machine() -> void:
	_state_machine = StateMachine.new()
	add_child(_state_machine)
	# Connect before start() so the initial state shows in the log too.
	_state_machine.state_changed.connect(_on_state_changed)

	if data != null and data.is_ranged():
		var reposition := RepositionState.new()
		reposition.enemy = self
		_state_machine.add_state("reposition", reposition)
		var flee := FleeState.new()
		flee.enemy = self
		_state_machine.add_state("flee", flee)
		# React to being shot by breaking off to find cover.
		_health.damaged.connect(_on_damaged)
		_state_machine.start("reposition")
	else:
		var chase := ChaseState.new()
		chase.enemy = self
		_state_machine.add_state("chase", chase)
		var strafe := StrafeState.new()
		strafe.enemy = self
		_state_machine.add_state("strafe", strafe)
		_state_machine.start("chase")


func _physics_process(delta: float) -> void:
	_melee_cooldown_remaining = maxf(_melee_cooldown_remaining - delta, 0.0)
	_ranged_cooldown_remaining = maxf(_ranged_cooldown_remaining - delta, 0.0)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	if _state_machine != null:
		_state_machine.physics_update(delta)
	move_and_slide()


# ── Helpers used by the AI states ─────────────────────────────────────────────

## The player node, or null. Group-based discovery, per ADR-0019's scope note.
func get_player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func stop_horizontal() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func ranged_cooldown_ready() -> bool:
	return _ranged_cooldown_remaining <= 0.0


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


func fire_at(target: Node3D) -> void:
	# Fire from roughly chest height so projectiles don't clip the floor.
	var from: Vector3 = global_position + Vector3(0.0, 0.8, 0.0)
	var direction: Vector3 = (target.global_position - from).normalized()
	if data.spell != null:
		# Same spells as the player, at baseline (Regular) damage — no quality, no drift.
		_cast_spell(data.spell, from, direction)
	elif data.attack_projectile != null:
		# Legacy projectile path for enemies defined before the spell field (ADR-0023).
		if Projectile.spawn(data.attack_projectile, from, direction,
				data.projectile_speed, data.damage, data.projectile_color) == null:
			return
	else:
		return
	_ranged_cooldown_remaining = data.attack_cooldown
	Log.write("[Enemy] %s fired at player" % data.display_name)


## Delivers a SpellData via the shared factories, picking projectile vs cone burst by
## cast_type. Enemy casts use the enemy collision layers (ADR-0010) and baseline damage.
func _cast_spell(spell: SpellData, from: Vector3, direction: Vector3) -> void:
	if spell.cast_type == SpellData.CastType.CONE:
		ConeArea.spawn(from, direction, spell.cone_range, spell.cone_angle_deg,
			spell.damage, spell.color, ENEMY_CONE_LIFETIME,
			ENEMY_CAST_LAYER, ENEMY_CAST_MASK, spell.cone_tick_interval)
	else:
		Projectile.spawn(spell.projectile_scene, from, direction,
			spell.projectile_speed, spell.damage, spell.color)


# ── Signal handlers ───────────────────────────────────────────────────────────

func _on_damaged(_amount: int) -> void:
	# Only ranged casters have a flee state; the call is ignored otherwise.
	_state_machine.transition_to("flee")


func _on_state_changed(from_name: String, to_name: String) -> void:
	var name_str: String = data.display_name if data != null else "Enemy"
	Log.write("[Enemy] %s state: %s -> %s" % [name_str, from_name, to_name])


func _on_hitbox_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if _melee_cooldown_remaining > 0.0:
		return
	if data == null or data.is_ranged():
		return
	var player_health: Health = Health.of(body)
	if player_health != null:
		player_health.take_damage(data.damage)
		Log.write("[Enemy] %s hit player for %d" % [data.display_name, data.damage])
	_melee_cooldown_remaining = MELEE_COOLDOWN


func _on_died() -> void:
	var name_str: String = data.display_name if data != null else "Unknown"
	Log.write("[Enemy] %s died" % name_str)
	EventBus.enemy_died.emit(self)
	queue_free()
