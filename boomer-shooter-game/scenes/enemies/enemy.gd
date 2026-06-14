class_name Enemy
extends CharacterBody3D

## Enemy data resource. Assign melee_chaser.tres or ranged_caster.tres in the editor.
@export var data: EnemyData

## Time between melee hits in seconds.
const MELEE_COOLDOWN: float = 1.0

@onready var _health: Health = $Health
@onready var _hitbox: Area3D = $Hitbox

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _melee_cooldown_remaining: float = 0.0
var _ranged_cooldown_remaining: float = 0.0
var _is_chasing: bool = false


func _ready() -> void:
	if data != null:
		_health.max_health = data.max_health
		_health.current_health = data.max_health
	_health.died.connect(_on_died)
	_hitbox.body_entered.connect(_on_hitbox_body_entered)


func _physics_process(delta: float) -> void:
	_melee_cooldown_remaining = maxf(_melee_cooldown_remaining - delta, 0.0)
	_ranged_cooldown_remaining = maxf(_ranged_cooldown_remaining - delta, 0.0)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	_update_horizontal_velocity()
	move_and_slide()


## Decides this frame's horizontal velocity from the player's position and the
## enemy's AI mode. Sets velocity.x/z only; the single move_and_slide() in
## _physics_process applies it.
func _update_horizontal_velocity() -> void:
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if player == null or data == null:
		_stop_horizontal()
		return

	var to_player: Vector3 = player.global_position - global_position
	var distance: float = to_player.length()

	if distance > data.detection_range:
		_is_chasing = false
		_stop_horizontal()
		return

	if not _is_chasing:
		_is_chasing = true
		Log.write("[Enemy] %s detected player" % data.display_name)

	if data.attack_projectile != null:
		_ranged_movement(to_player, distance, player)
	else:
		_melee_movement(to_player)


func _stop_horizontal() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _melee_movement(to_player: Vector3) -> void:
	var dir: Vector3 = to_player.normalized()
	velocity.x = dir.x * data.move_speed
	velocity.z = dir.z * data.move_speed


func _ranged_movement(to_player: Vector3, distance: float, player: Node3D) -> void:
	var dir: Vector3 = to_player.normalized()

	# Keep preferred distance: advance if too far, back off if too close.
	if distance > data.preferred_distance * 1.2:
		velocity.x = dir.x * data.move_speed
		velocity.z = dir.z * data.move_speed
	elif distance < data.preferred_distance * 0.8:
		velocity.x = -dir.x * data.move_speed
		velocity.z = -dir.z * data.move_speed
	else:
		_stop_horizontal()

	# Fire when within attack range and cooldown ready.
	if distance <= data.attack_range and _ranged_cooldown_remaining <= 0.0:
		_fire_at(player)


func _fire_at(target: Node3D) -> void:
	# Fire from roughly chest height so projectiles don't clip the floor.
	var from: Vector3 = global_position + Vector3(0.0, 0.8, 0.0)
	var direction: Vector3 = (target.global_position - from).normalized()
	var projectile: Projectile = Projectile.spawn(
		data.attack_projectile, from, direction, data.projectile_speed, data.damage
	)
	if projectile == null:
		return
	_ranged_cooldown_remaining = data.attack_cooldown
	Log.write("[Enemy] %s fired at player" % data.display_name)


func _on_hitbox_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if _melee_cooldown_remaining > 0.0:
		return
	if data == null or data.attack_projectile != null:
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
