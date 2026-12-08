class_name Projectile
extends Area3D

## Lifetime in seconds before the projectile auto-destroys (prevents leaks).
const LIFETIME: float = 5.0
const WORLD_LAYER: int = 1
const IMPACT_SURFACE_OFFSET: float = 0.12

## Billboard visual, editor-wired in the scene (ADR-0019). Left empty on scenes that
## use a different visual (e.g. enemy_projectile.tscn keeps its mesh) — all sprite
## logic below no-ops when this is null, so those projectiles are untouched.
@export var sprite: Sprite3D
## Subtle in-flight pulse: cycles/second and peak scale deviation (0.12 = ±12%).
@export var pulse_speed: float = 8.0
@export var pulse_amount: float = 0.12

var _direction: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _damage: int = 0
var _launched: bool = false
var _pulse_time: float = 0.0
## The actor that fired this projectile, carried through to take_damage so the
## victim can aggro its attacker (ADR-0024). Null when unknown.
var _source: Node = null
var _enemy_death_frames: SpriteFrames
var _impact_frames: SpriteFrames

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)
	# Paint the procedural glow once; modulate (set via set_tint) colors it per spell.
	if sprite != null:
		sprite.texture = make_glow_texture()

## Spawns a projectile into the active scene tree, positions it, and launches it.
## The single owner of "how a projectile enters the world" — used by the player's
## SpellCaster and by ranged enemies (ADR-0020). Returns the Projectile, or null
## if the scene is missing or does not instantiate as a Projectile. The optional
## color tints the billboard sprite; it defaults to white so existing callers and
## non-sprite projectiles are unaffected. `source` is the firing actor (ADR-0024),
## defaulting to null so older callers are unaffected. `layer` / `mask` override the
## scene's collision layers when >= 0 — enemies casting a player spell pass the
## enemy-projectile layers so the bolt cannot hit enemies, itself included (ADR-0010).
static func spawn(scene: PackedScene, from: Vector3, dir: Vector3, speed: float, damage: int,
		color: Color = Color.WHITE, source: Node = null, layer: int = -1, mask: int = -1,
		enemy_death_frames: SpriteFrames = null, impact_frames: SpriteFrames = null) -> Projectile:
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
	projectile._source = source
	projectile._enemy_death_frames = enemy_death_frames
	projectile._impact_frames = impact_frames
	if layer >= 0:
		projectile.collision_layer = layer
	if mask >= 0:
		projectile.collision_mask = mask
	projectile.launch(dir, speed, damage)
	projectile.set_tint(color)
	return projectile


## Call this immediately after instantiating and adding to the scene tree.
func launch(direction: Vector3, speed: float, damage: int) -> void:
	_direction = direction.normalized()
	_speed = speed
	_damage = damage
	_launched = true
	Log.info("Projectile", "Launched: speed=%.1f damage=%d" % [speed, damage])


## Tints the billboard sprite to the firing spell's color. Set once at spawn so the
## bolt keeps that color for its whole flight. Safe no-op when there is no sprite.
func set_tint(color: Color) -> void:
	if sprite != null:
		sprite.modulate = color


func _process(delta: float) -> void:
	# Cosmetic pulse only — scales the sprite, never the CollisionShape3D.
	if sprite == null:
		return
	_pulse_time += delta
	sprite.scale = Vector3.ONE * pulse_scale(_pulse_time, pulse_speed, pulse_amount)


func _physics_process(delta: float) -> void:
	if not _launched or is_queued_for_deletion():
		return
	var next_position: Vector3 = global_position + _direction * _speed * delta
	if _impact_frames != null and next_position != global_position:
		# A fast bolt can cross a wall between physics ticks. Test the whole step
		# and place the burst in front of the surface using its outward normal.
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position, next_position, collision_mask)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_layer: int = PhysicsServer3D.body_get_collision_layer(hit["rid"])
			if (hit_layer & WORLD_LAYER) != 0:
				var point: Vector3 = hit["position"]
				var normal: Vector3 = hit["normal"]
				_spawn_impact(point + normal * IMPACT_SURFACE_OFFSET)
				queue_free()
				return
	global_position = next_position


func _on_body_entered(body: Node3D) -> void:
	# Several overlap signals can arrive before a queued deletion takes effect.
	if is_queued_for_deletion():
		return
	queue_free()
	_spawn_impact(global_position - _direction * IMPACT_SURFACE_OFFSET)
	# Find a Health component on the hit body via the centralized resolver (ADR-0018).
	var health: Health = Health.of(body)
	if health != null:
		health.take_damage(_damage, _source, _enemy_death_frames)
		Log.info("Projectile", "Hit %s for %d damage" % [body.name, _damage])


func _spawn_impact(impact_position: Vector3) -> void:
	const ANIMATION: StringName = &"impact"
	if _impact_frames == null or not _impact_frames.has_animation(ANIMATION):
		return
	if _impact_frames.get_frame_count(ANIMATION) == 0 or _impact_frames.get_animation_loop(ANIMATION):
		return

	var burst: AnimatedSprite3D = AnimatedSprite3D.new()
	burst.name = "ProjectileImpact"
	burst.sprite_frames = _impact_frames
	burst.animation = ANIMATION
	burst.autoplay = ANIMATION
	burst.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	burst.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	burst.pixel_size = 0.025
	burst.top_level = true
	burst.position = impact_position
	burst.animation_finished.connect(burst.queue_free)
	var level: Node = get_tree().current_scene
	if level == null:
		level = get_parent()
	level.add_child.call_deferred(burst)


## Builds a soft round glow: a white core fading to a transparent edge. White so the
## sprite's modulate can tint it to any spell color. Pure — unit-testable without a
## node (mirrors hud.icon_for).
static func make_glow_texture(size: int = 32) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	var radius := float(size) * 0.5
	for y in size:
		for x in size:
			var dist := Vector2(x + 0.5, y + 0.5).distance_to(center) / radius
			var alpha := clampf(1.0 - dist, 0.0, 1.0)
			alpha *= alpha  # squared falloff → soft halo with a brighter core
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(img)


## Pulse multiplier in [1 - amount, 1 + amount]; 1.0 at time 0. Pure — unit-testable.
static func pulse_scale(time: float, speed: float, amount: float) -> float:
	return 1.0 + sin(time * speed) * amount
