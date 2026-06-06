class_name Projectile
extends Area3D

## Lifetime in seconds before the projectile auto-destroys (prevents leaks).
const LIFETIME: float = 5.0

var _direction: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _damage: int = 0
var _launched: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)

## Call this immediately after instantiating and adding to the scene tree.
func launch(direction: Vector3, speed: float, damage: int) -> void:
	_direction = direction.normalized()
	_speed = speed
	_damage = damage
	_launched = true
	Log.write("[Projectile] Launched: speed=%.1f damage=%d" % [speed, damage])

func _physics_process(delta: float) -> void:
	if not _launched:
		return
	global_position += _direction * _speed * delta

func _on_body_entered(body: Node3D) -> void:
	# Find a Health component on the hit body (or its children).
	var health: Health = body.get_node_or_null("Health") as Health
	if health != null:
		health.take_damage(_damage)
		Log.write("[Projectile] Hit %s for %d damage" % [body.name, _damage])
	queue_free()
