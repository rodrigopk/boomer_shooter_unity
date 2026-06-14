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

## Spawns a projectile into the active scene tree, positions it, and launches it.
## The single owner of "how a projectile enters the world" — used by the player's
## SpellCaster and by ranged enemies (ADR-0020). Returns the Projectile, or null
## if the scene is missing or does not instantiate as a Projectile.
static func spawn(scene: PackedScene, from: Vector3, dir: Vector3, speed: float, damage: int) -> Projectile:
	if scene == null:
		return null
	var projectile: Projectile = scene.instantiate() as Projectile
	if projectile == null:
		return null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		projectile.free()
		return null
	tree.root.add_child(projectile)
	projectile.global_position = from
	projectile.launch(dir, speed, damage)
	return projectile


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
	# Find a Health component on the hit body via the centralized resolver (ADR-0018).
	var health: Health = Health.of(body)
	if health != null:
		health.take_damage(_damage)
		Log.write("[Projectile] Hit %s for %d damage" % [body.name, _damage])
	queue_free()
