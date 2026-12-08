class_name ConeArea
extends Area3D

const SpellImpact = preload("res://scenes/spells/spell_impact.gd")

## A short-range area-of-effect cone, the CONE cast_type's delivery (ADR-0023). It is
## the sibling of Projectile.spawn: a static factory owns "how a cone enters the world".
##
## Damage is applied per tick to every body that is both inside a broad-phase sphere
## (radius = range) AND has any part of its body within the forward cone — sampled
## feet-to-head along its collision shape (body_sample_points + in_cone_any), so a cone
## that visibly passes through a body hits it even when it misses the body's centre
## (the player's cone is tilted 18° down from the aim; plans/ice-cone-hit-test-fix.md). Damage resolution reuses the centralized Health lookup
## (ADR-0018) and the collision layers from ADR-0010, identical to projectiles.
##
## Two lifecycles:
##   • lifetime <= 0 → a caller-owned persistent beam. The player's SpellCaster re-aims
##     it to the muzzle each frame, drives apply_damage_tick() on the spell's interval,
##     and frees it when the fire button is released or charges run out.
##   • lifetime  > 0 → a self-expiring burst (enemy casts). It ticks its own damage and
##     frees itself after `lifetime` seconds.

## Player cast layers (ADR-0010): occupies player_projectile(4), detects world(1)+enemy(3).
const PLAYER_LAYER: int = 8
const PLAYER_MASK: int = 5

var _damage: int = 0
var _range: float = 0.0
var _half_angle: float = 0.0
var _forward: Vector3 = Vector3.FORWARD
var _color: Color = Color.WHITE
## The actor casting this cone, carried through to take_damage so victims can
## aggro their attacker (ADR-0024). Null when unknown.
var _source: Node = null
var _enemy_death_frames: SpriteFrames
var _impact_frames: SpriteFrames

## Seconds between self-driven damage ticks (burst mode only).
var tick_interval: float = 0.5
var _self_tick: bool = false
var _tick_accum: float = 0.0


## Builds a cone, adds it to the active scene tree, and aims it. Mirrors
## Projectile.spawn (ADR-0020). `lifetime > 0` makes it a self-expiring burst; the
## default 0 leaves it caller-owned. Returns the ConeArea, or null if there is no tree.
static func spawn(from: Vector3, dir: Vector3, range_m: float, angle_deg: float,
		damage: int, color: Color = Color.WHITE, lifetime: float = 0.0,
		layer: int = PLAYER_LAYER, mask: int = PLAYER_MASK,
		tick: float = 0.5, source: Node = null,
		enemy_death_frames: SpriteFrames = null, impact_frames: SpriteFrames = null) -> ConeArea:
	var cone := ConeArea.new()
	cone._range = range_m
	cone._half_angle = deg_to_rad(angle_deg) * 0.5
	cone._damage = damage
	cone._color = color
	cone._source = source
	cone._enemy_death_frames = enemy_death_frames
	cone._impact_frames = impact_frames
	cone.tick_interval = tick
	cone._self_tick = lifetime > 0.0
	cone.collision_layer = layer
	cone.collision_mask = mask

	# Broad-phase detector: a sphere of radius=range; the forward/angle filter happens
	# per-tick in in_cone(), so the sphere only needs to be generous, not cone-shaped.
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = range_m
	shape.shape = sphere
	cone.add_child(shape)
	cone._build_visual()

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		cone.free()
		return null
	tree.root.add_child(cone)
	cone.aim(from, dir)
	if lifetime > 0.0:
		cone.get_tree().create_timer(lifetime).timeout.connect(cone.queue_free)
	Log.info("ConeArea", "Spawned: range=%.1f angle=%.0f damage=%d lifetime=%.2f"
		% [range_m, angle_deg, damage, lifetime])
	return cone


func _ready() -> void:
	monitoring = true


## Repositions the cone at `origin` and points it along `dir`. The player caster calls
## this every frame so the beam tracks the muzzle. Damage uses the stored `_forward`;
## the node basis is oriented only for the visual (guarded against a degenerate up).
func aim(origin: Vector3, dir: Vector3) -> void:
	_forward = dir.normalized() if dir.length() > 0.0 else Vector3.FORWARD
	global_position = origin
	var up: Vector3 = Vector3.UP
	if absf(_forward.dot(up)) > 0.99:
		up = Vector3.RIGHT  # avoid look_at singularity when aiming near-vertical
	look_at(origin + _forward, up)


func _physics_process(delta: float) -> void:
	if not _self_tick:
		return
	_tick_accum += delta
	if _tick_accum >= tick_interval:
		_tick_accum -= tick_interval
		apply_damage_tick()


## Applies one tick of damage to every overlapping body inside the cone. Called by the
## caster (persistent beam) or by _physics_process (self-expiring burst).
func apply_damage_tick() -> void:
	for body in get_overlapping_bodies():
		if not in_cone_any(global_position, _forward, body_sample_points(body), _range, _half_angle):
			continue
		var health: Health = Health.of(body)
		if health == null or health.is_dead() or _damage <= 0:
			continue
		if _impact_frames != null:
			var sprite: Sprite3D = body.get_node_or_null("Sprite3D") as Sprite3D
			if sprite != null:
				var centre: Vector3 = sprite.global_position
				centre.y += sprite.offset.y * sprite.pixel_size
				# Keep the flakes in front of the target's billboard as seen by the caster.
				var toward_caster: Vector3 = global_position - centre
				toward_caster.y = 0.0
				SpellImpact.play(self, _impact_frames, centre + toward_caster.normalized() * 0.16)
		health.take_damage(_damage, _source, _enemy_death_frames)
		Log.debug("ConeArea", "Tick %s for %d damage" % [body.name, _damage])


## True when `point` is inside the cone: within `range_m` of `origin` and within
## `half_angle` (radians) of `forward`. Pure — unit-testable without a physics world
## (mirrors the pure-static pattern in projectile.gd).
static func in_cone(origin: Vector3, forward: Vector3, point: Vector3,
		range_m: float, half_angle: float) -> bool:
	var to_point: Vector3 = point - origin
	var dist: float = to_point.length()
	if dist > range_m:
		return false
	if dist <= 0.0001:
		return true  # a body sitting on the muzzle counts as inside
	var cos_to_point: float = forward.normalized().dot(to_point / dist)
	return cos_to_point >= cos(half_angle)


## True when any of `points` is inside the cone (see in_cone). Pure.
static func in_cone_any(origin: Vector3, forward: Vector3, points: Array[Vector3],
		range_m: float, half_angle: float) -> bool:
	for p in points:
		if in_cone(origin, forward, p, range_m, half_angle):
			return true
	return false


## Points along a body's vertical axis — feet, waist, centre, chest, head — taken from
## its "CollisionShape3D" child's height (capsule, cylinder, box, sphere). A body
## without such a child is just its origin.
static func body_sample_points(body: Node3D) -> Array[Vector3]:
	var shape_node := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null or shape_node.shape == null:
		return [body.global_position] as Array[Vector3]
	var half_height: float = _shape_height(shape_node.shape) * 0.5
	var centre: Vector3 = shape_node.global_position
	var points: Array[Vector3] = []
	for k in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		points.append(centre + Vector3.UP * half_height * k)
	return points


static func _shape_height(shape: Shape3D) -> float:
	if shape is CapsuleShape3D:
		return (shape as CapsuleShape3D).height
	if shape is CylinderShape3D:
		return (shape as CylinderShape3D).height
	if shape is BoxShape3D:
		return (shape as BoxShape3D).size.y
	if shape is SphereShape3D:
		return (shape as SphereShape3D).radius * 2.0
	return 0.0


## Radius of the cone's far (wide) end — used to size the visual mesh. Pure.
static func bottom_radius(range_m: float, half_angle: float) -> float:
	return range_m * tan(half_angle)


## Builds a translucent, tinted cone mesh (programmer art). Tip at the muzzle, wide end
## at `range`. Oriented so its height runs along the node's local -Z (forward).
func _build_visual() -> void:
	var vis := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.03           # near-point tip at the muzzle
	mesh.bottom_radius = bottom_radius(_range, _half_angle)
	mesh.height = _range
	vis.mesh = mesh
	# CylinderMesh runs along +Y with the narrow top (the tip) at +Y. Rotate +90° about X
	# so the tip maps to -Z (the node's forward) and the wide base to +Z, then push the
	# whole mesh forward by half its height so the tip sits at the muzzle (origin) and the
	# wide end opens out to -Z range.
	vis.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	vis.position = Vector3(0.0, 0.0, -_range * 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(_color.r, _color.g, _color.b, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = _color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vis.material_override = mat
	add_child(vis)
