class_name ConeArea
extends Area3D

const SpellImpact = preload("res://scenes/spells/spell_impact.gd")

## A short-range area-of-effect cone, the CONE cast_type's delivery (ADR-0023). It is
## the sibling of Projectile.spawn: a static factory owns "how a cone enters the world".
##
## Each tick queries a convex cone against the full collision shapes of nearby bodies.
## The hull and the visual share the same tip, angle and flat far end.
##
## Two lifecycles:
##   • lifetime <= 0 → a caller-owned persistent beam. The player's SpellCaster re-aims
##     it to the muzzle each frame, drives apply_damage_tick() on the spell's interval,
##     and frees it when the fire button is released or the spell is switched.
##   • lifetime  > 0 → a self-expiring burst (enemy casts). It ticks its own damage and
##     frees itself after `lifetime` seconds.

## Player cast layers (ADR-0010): occupies player_projectile(4), detects world(1)+enemy(3).
const PLAYER_LAYER: int = 8
const PLAYER_MASK: int = 5
const CONE_SIDES: int = 32
const QUERY_BATCH_SIZE: int = 32
const STREAK_COUNT: int = 96
const FLAKE_COUNT: int = 24
const CRYSTAL_COUNT: int = 28

const SNOWFLAKE: Array[String] = [
	"....W....",
	"...BWB...",
	"W...W...W",
	".WW.W.WW.",
	"..BWWWB..",
	".WW.W.WW.",
	"W...W...W",
	"...BWB...",
	"....W....",
]
const ICE_CRYSTAL: Array[String] = [
	"....W....",
	"...WLB...",
	"..WLLDB..",
	"..WLLDB..",
	"..WLLDB..",
	"..WLLDB..",
	"...LDB...",
	"....B....",
	".........",
]
const ICE_COLORS: Dictionary[String, Color] = {
	"W": Color("#ffffff"),
	"L": Color("#cbdbfc"),
	"B": Color("#5fcde4"),
	"D": Color("#639bff"),
}

var _hit_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _streaks: MultiMesh
var _flakes: MultiMesh
var _crystals: MultiMesh
var _particle_paths: Array[Vector3] = []
var _spray_time: float = 0.0

var _damage: int = 0
var _range: float = 0.0
var _half_angle: float = 0.0
var _color: Color = Color.WHITE
## The actor casting this cone, carried through to take_damage so victims can
## aggro their attacker (ADR-0024). Null when unknown.
var _source: Node = null
var _enemy_death_frames: SpriteFrames
var _impact_frames: SpriteFrames
var _spell: SpellData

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
		enemy_death_frames: SpriteFrames = null, impact_frames: SpriteFrames = null,
		spell: SpellData = null) -> ConeArea:
	var cone := ConeArea.new()
	cone._range = range_m
	cone._half_angle = deg_to_rad(angle_deg) * 0.5
	cone._damage = damage
	cone._color = color
	cone._source = source
	cone._enemy_death_frames = enemy_death_frames
	cone._impact_frames = impact_frames
	cone._spell = spell
	cone.tick_interval = tick
	cone._self_tick = lifetime > 0.0
	cone.process_priority = 2
	cone.collision_layer = layer
	cone.collision_mask = mask

	cone._build_shape(mask)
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


## Repositions the cone at `origin` and points it along `dir`. The player caster calls
## this every frame so the visuals and damage volume track the muzzle together.
func aim(origin: Vector3, dir: Vector3) -> void:
	var forward: Vector3 = dir.normalized() if dir.length() > 0.0 else Vector3.FORWARD
	global_position = origin
	var up: Vector3 = Vector3.UP
	if absf(forward.dot(up)) > 0.99:
		up = Vector3.RIGHT  # avoid look_at singularity when aiming near-vertical
	look_at(origin + forward, up)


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
	if _damage <= 0:
		return
	# A direct query uses the current aim, including the tick on the spawn frame.
	_hit_query.transform = global_transform
	var excluded: Array[RID] = []
	if is_instance_valid(_source) and _source is CollisionObject3D:
		excluded.append((_source as CollisionObject3D).get_rid())
	_hit_query.exclude = excluded
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var hits: Array[Dictionary] = space.intersect_shape(_hit_query, QUERY_BATCH_SIZE)
	while not hits.is_empty():
		# A body can have several overlapping shapes. Handle it once per tick.
		for hit: Dictionary in hits:
			var rid: RID = hit["rid"]
			if rid in excluded:
				continue
			excluded.append(rid)
			_damage_body(hit["collider"] as Node3D)
		if hits.size() < QUERY_BATCH_SIZE:
			break
		_hit_query.exclude = excluded
		hits = space.intersect_shape(_hit_query, QUERY_BATCH_SIZE)


func _damage_body(body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	var health: Health = Health.of(body)
	if health == null or health.is_dead():
		return
	if _impact_frames != null:
		var sprite: Sprite3D = body.get_node_or_null("Sprite3D") as Sprite3D
		if sprite != null:
			var centre: Vector3 = sprite.global_position
			centre.y += sprite.offset.y * sprite.pixel_size
			# Keep the flakes in front of the target's billboard as seen by the caster.
			var toward_caster: Vector3 = global_position - centre
			toward_caster.y = 0.0
			SpellImpact.play(self, _impact_frames, centre + toward_caster.normalized() * 0.16)
	# The attacker may have died and been freed since casting. A freed object cannot be
	# passed as a Node, so the hit lands with no attacker instead.
	if not is_instance_valid(_source):
		_source = null
	var kind: Health.DamageKind = _spell.damage_kind if _spell != null else Health.DamageKind.CUT
	health.take_damage(_damage, _source, _enemy_death_frames, kind)
	if _spell != null:
		EventBus.spell_damage_dealt.emit(_spell, _source, _damage, health.is_dead())
	Log.debug("ConeArea", "Tick %s for %d damage" % [body.name, _damage])


func _build_shape(mask: int) -> void:
	var points: PackedVector3Array = [Vector3.ZERO]
	var radius: float = _range * tan(_half_angle)
	for side: int in range(CONE_SIDES):
		var angle: float = TAU * side / CONE_SIDES
		points.append(Vector3(cos(angle) * radius, sin(angle) * radius, -_range))
	var hull: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	hull.points = points
	_hit_query.shape = hull
	_hit_query.collision_mask = mask


func _build_visual() -> void:
	var vis: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = _range * tan(_half_angle)
	mesh.height = _range
	mesh.radial_segments = CONE_SIDES
	mesh.rings = 0
	mesh.cap_bottom = false
	mesh.cap_top = false
	vis.mesh = mesh
	# Rotate the narrow +Y tip toward +Z, then put that tip at the muzzle.
	vis.rotation.x = PI * 0.5
	vis.position.z = -_range * 0.5
	var mist: StandardMaterial3D = StandardMaterial3D.new()
	mist.albedo_color = Color(_color, 0.055)
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vis.material_override = mist
	add_child(vis)

	var streak_mesh: BoxMesh = BoxMesh.new()
	streak_mesh.size = Vector3(0.022, 0.022, 1.0)
	var frost: StandardMaterial3D = StandardMaterial3D.new()
	frost.albedo_color = _color.lerp(Color.WHITE, 0.65)
	frost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_mesh.material = frost

	_streaks = _add_particle_mesh(streak_mesh, STREAK_COUNT)
	_flakes = _add_particle_mesh(_frost_sprite(SNOWFLAKE), FLAKE_COUNT)
	_crystals = _add_particle_mesh(_frost_sprite(ICE_CRYSTAL), CRYSTAL_COUNT)
	# Give the spray its own random stream so the effect cannot alter combat rolls.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for index: int in range(STREAK_COUNT + FLAKE_COUNT + CRYSTAL_COUNT):
		var angle: float = rng.randf_range(0.0, TAU)
		var radius: float = mesh.bottom_radius * sqrt(rng.randf()) * 0.98
		_particle_paths.append(Vector3(cos(angle) * radius, sin(angle) * radius, -_range))

func _ready() -> void:
	_process(0.0)


func _add_particle_mesh(mesh: Mesh, count: int) -> MultiMesh:
	var particles: MultiMesh = MultiMesh.new()
	particles.transform_format = MultiMesh.TRANSFORM_3D
	particles.mesh = mesh
	particles.instance_count = count
	var spray: MultiMeshInstance3D = MultiMeshInstance3D.new()
	spray.multimesh = particles
	add_child(spray)
	return particles


func _frost_sprite(rows: Array[String]) -> QuadMesh:
	# Small pixel sprites keep their silhouettes at the game's low resolution.
	var pixels: Image = Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y: int in range(rows.size()):
		for x: int in range(rows[y].length()):
			pixels.set_pixel(x, y, ICE_COLORS.get(rows[y][x], Color.TRANSPARENT))
	var frost: StandardMaterial3D = StandardMaterial3D.new()
	frost.albedo_texture = ImageTexture.create_from_image(pixels)
	frost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	frost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = frost
	return quad


func _process(delta: float) -> void:
	_spray_time = fposmod(_spray_time + delta, 1.0)
	for index: int in range(STREAK_COUNT):
		var path: Vector3 = _particle_paths[index]
		var progress: float = fposmod(_spray_time * (3.0 + index % 3)
			+ float(index) / STREAK_COUNT, 1.0)
		# Grow and shrink each streak inside the cone so it fades into the spray
		# at the muzzle and breaks up before it reaches the far edge.
		var half_length: float = minf(0.045, minf(progress, 1.0 - progress))
		var width: float = lerpf(0.35, 1.0, progress)
		var basis: Basis = Basis.looking_at(path).scaled_local(
			Vector3(width, width, 2.0 * half_length * path.length()))
		_streaks.set_instance_transform(index, Transform3D(basis, path * progress))

	var camera: Camera3D = get_viewport().get_camera_3d()
	var billboard: Basis = global_basis.inverse() * camera.global_basis if camera else Basis.IDENTITY
	_animate_frost(_flakes, STREAK_COUNT, billboard, 2.0, 0.026)
	_animate_frost(_crystals, STREAK_COUNT + FLAKE_COUNT, billboard, 3.0, 0.032)


func _animate_frost(particles: MultiMesh, first_path: int, billboard: Basis,
		speed: float, size_m: float) -> void:
	for index: int in range(particles.instance_count):
		var progress: float = fposmod(_spray_time * speed + float(index) / particles.instance_count, 1.0)
		var spin: float = TAU * (_spray_time + float(index) * 0.37)
		var scale_m: float = size_m * minf(progress * 5.0, (1.0 - progress) * 7.0)
		var basis: Basis = (billboard * Basis(Vector3.BACK, spin)).scaled_local(Vector3.ONE * scale_m)
		particles.set_instance_transform(index, Transform3D(basis, _particle_paths[first_path + index] * progress))
