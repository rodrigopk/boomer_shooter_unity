class_name Enemy
extends CharacterBody3D

## Enemy data resource. Assign melee_chaser.tres in the editor.
@export var data: EnemyData

## Time between melee hits in seconds.
const MELEE_COOLDOWN: float = 1.0

@onready var _health: Health = $Health
@onready var _hitbox: Area3D = $Hitbox

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _melee_cooldown_remaining: float = 0.0
var _is_chasing: bool = false

func _ready() -> void:
	if data != null:
		_health.max_health = data.max_health
		_health.current_health = data.max_health
	_health.died.connect(_on_died)
	_hitbox.body_entered.connect(_on_hitbox_body_entered)

func _physics_process(delta: float) -> void:
	_melee_cooldown_remaining = maxf(_melee_cooldown_remaining - delta, 0.0)

	# Apply gravity.
	if not is_on_floor():
		velocity.y -= _gravity * delta

	# Chase logic.
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var to_player: Vector3 = player.global_position - global_position
	var distance: float = to_player.length()

	if data == null:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if distance <= data.detection_range:
		if not _is_chasing:
			_is_chasing = true
			Log.write("[Enemy] %s began chasing player" % data.display_name)
		var dir: Vector3 = to_player.normalized()
		velocity.x = dir.x * data.move_speed
		velocity.z = dir.z * data.move_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_is_chasing = false

	move_and_slide()

func _on_hitbox_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if _melee_cooldown_remaining > 0.0:
		return
	if data == null:
		return
	var player_health: Health = body.get_node_or_null("Health") as Health
	if player_health != null:
		player_health.take_damage(data.damage)
		Log.write("[Enemy] %s hit player for %d" % [data.display_name, data.damage])
	_melee_cooldown_remaining = MELEE_COOLDOWN

func _on_died() -> void:
	var name_str: String = data.display_name if data != null else "Unknown"
	Log.write("[Enemy] %s died" % name_str)
	if Engine.has_singleton("EventBus"):
		EventBus.enemy_died.emit(self)
	queue_free()
