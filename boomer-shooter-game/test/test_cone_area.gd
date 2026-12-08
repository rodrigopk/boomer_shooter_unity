extends GutTest

const ConeAreaScript = preload("res://scenes/spells/cone_area.gd")
const HealthScript = preload("res://scripts/components/health.gd")


# ── Pure geometry ───────────────────────────────────────────────────────────────

func test_in_cone_directly_ahead() -> void:
	var half := deg_to_rad(20.0)
	assert_true(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3(0, 0, -3), 6.0, half), "a point straight ahead within range is inside")


func test_in_cone_behind_is_outside() -> void:
	var half := deg_to_rad(20.0)
	assert_false(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3(0, 0, 3), 6.0, half), "a point directly behind is outside")


func test_in_cone_beyond_range_is_outside() -> void:
	var half := deg_to_rad(20.0)
	assert_false(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3(0, 0, -10), 6.0, half), "a point past the range is outside")


func test_in_cone_outside_angle_is_outside() -> void:
	var half := deg_to_rad(20.0)
	# 45° off-axis but within range — outside a 20° half-angle cone.
	assert_false(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3(3, 0, -3), 6.0, half), "a point wider than the half-angle is outside")


func test_in_cone_on_muzzle_is_inside() -> void:
	var half := deg_to_rad(20.0)
	assert_true(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3.ZERO, 6.0, half), "a body on the muzzle counts as inside")


func test_bottom_radius() -> void:
	# range * tan(half_angle); tan(45°) = 1 → bottom radius == range.
	assert_almost_eq(ConeAreaScript.bottom_radius(5.0, deg_to_rad(45.0)), 5.0, 0.001,
		"bottom radius is range * tan(half_angle)")


# ── Integration: damage application ──────────────────────────────────────────────

func _body_with_health(layer: int) -> Node3D:
	# A minimal physics body on the given layer with a Health child (ADR-0018 resolver
	# looks for a child named "Health").
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE
	shape.shape = box
	body.add_child(shape)
	var health := HealthScript.new()
	health.name = "Health"
	health.max_health = 100
	body.add_child(health)
	return body


func test_apply_damage_tick_damages_body_inside_cone() -> void:
	var death_frames := SpriteFrames.new()
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10, Color.WHITE, 0.0, ConeArea.PLAYER_LAYER, ConeArea.PLAYER_MASK,
		0.5, null, death_frames)
	autoqfree(cone)
	# Enemy layer is index 3 → collision_layer bit value 4; the player cone's mask (5)
	# detects it.
	var body := _body_with_health(4)
	add_child_autofree(body)
	body.global_position = Vector3(0, 0, -3)  # straight ahead, in range

	# Let the physics server register the overlap.
	await get_tree().physics_frame
	await get_tree().physics_frame

	cone.apply_damage_tick()
	var health: Health = Health.of(body)
	assert_eq(health.current_health, 90, "a body inside the cone takes one tick of damage")
	assert_null(health.death_frames)
	health.take_damage(80)
	cone.apply_damage_tick()
	assert_eq(health.death_frames, death_frames, "the lethal cone tick carries its animation")


func test_apply_damage_tick_ignores_body_outside_cone() -> void:
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10)
	autoqfree(cone)
	var body := _body_with_health(4)
	add_child_autofree(body)
	body.global_position = Vector3(0, 0, 3)  # directly behind the muzzle

	await get_tree().physics_frame
	await get_tree().physics_frame

	cone.apply_damage_tick()
	var health: Health = Health.of(body)
	assert_eq(health.current_health, 100, "a body behind the cone takes no damage")


func test_self_expiring_burst_frees_itself() -> void:
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10, Color.WHITE, 0.05)  # 0.05s lifetime burst
	assert_true(is_instance_valid(cone), "burst exists right after spawn")
	await get_tree().create_timer(0.15).timeout
	assert_false(is_instance_valid(cone), "burst frees itself after its lifetime")


func test_caller_owned_beam_persists() -> void:
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10)  # lifetime defaults to 0 → caller-owned
	autoqfree(cone)
	await get_tree().create_timer(0.15).timeout
	assert_true(is_instance_valid(cone), "a caller-owned beam is not auto-freed")


# ── Whole-body hit test (plans/ice-cone-hit-test-fix.md) ───────────────────────

func test_in_cone_any_true_when_one_point_inside() -> void:
	var pts: Array[Vector3] = [Vector3(0, 5, -3), Vector3(0, 0, -3)]
	assert_true(ConeAreaScript.in_cone_any(Vector3.ZERO, Vector3.FORWARD, pts, 6.0, deg_to_rad(20.0)))


func test_in_cone_any_false_when_no_point_inside() -> void:
	var pts: Array[Vector3] = [Vector3(0, 5, -3), Vector3(0, 0, 3)]
	assert_false(ConeAreaScript.in_cone_any(Vector3.ZERO, Vector3.FORWARD, pts, 6.0, deg_to_rad(20.0)))


func test_in_cone_any_respects_range() -> void:
	var pts: Array[Vector3] = [Vector3(0, 0, -7)]
	assert_false(ConeAreaScript.in_cone_any(Vector3.ZERO, Vector3.FORWARD, pts, 6.0, deg_to_rad(20.0)))


func _capsule_body(height: float, shape_offset: Vector3) -> Node3D:
	var body := Node3D.new()
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = height
	shape.shape = capsule
	shape.position = shape_offset
	body.add_child(shape)
	add_child_autofree(body)
	return body


func test_body_sample_points_span_capsule_height() -> void:
	var body := _capsule_body(1.8, Vector3.ZERO)
	body.global_position = Vector3(1, 0.9, 2)
	var pts: Array[Vector3] = ConeAreaScript.body_sample_points(body)
	var ys: Array = pts.map(func(p: Vector3) -> float: return p.y)
	assert_almost_eq(ys.min(), 0.0, 0.001, "feet")
	assert_almost_eq(ys.max(), 1.8, 0.001, "head")
	assert_true(pts.has(Vector3(1, 0.9, 2)), "includes the centre")


func test_body_sample_points_follow_shape_offset() -> void:
	var body := _capsule_body(1.8, Vector3(0, 0.9, 0))  # player-style: origin at the feet
	body.global_position = Vector3.ZERO
	var ys: Array = ConeAreaScript.body_sample_points(body).map(func(p: Vector3) -> float: return p.y)
	assert_almost_eq(ys.min(), 0.0, 0.001)
	assert_almost_eq(ys.max(), 1.8, 0.001)


func test_body_sample_points_without_shape_is_origin() -> void:
	var body := Node3D.new()
	add_child_autofree(body)
	body.global_position = Vector3(3, 1, 0)
	assert_eq(ConeAreaScript.body_sample_points(body), [Vector3(3, 1, 0)] as Array[Vector3])


func test_player_framed_cone_hits_enemy_it_visibly_covers() -> void:
	# Regression: crosshair on an enemy 2.5 m ahead. The player's cone sprays from
	# 0.45 m below the eye, tilted 18° down from the aim (SpellCaster.CONE_*).
	var enemy := _capsule_body(1.8, Vector3.ZERO)
	enemy.global_position = Vector3(0, 0.9, -2.5)  # enemy origin = body centre
	var eye := Vector3(0, 1.6, 0)
	var aim: Vector3 = (enemy.global_position - eye).normalized()
	var right: Vector3 = aim.cross(Vector3.UP).normalized()
	var dir: Vector3 = aim.rotated(right, -SpellCaster.CONE_PITCH_DOWN)
	var origin: Vector3 = eye + Vector3.DOWN * SpellCaster.CONE_ORIGIN_DROP + aim * SpellCaster.CONE_ORIGIN_FORWARD
	var half: float = deg_to_rad(40.0) * 0.5
	assert_false(ConeAreaScript.in_cone(origin, dir, enemy.global_position, 6.0, half),
		"the old centre-point test misses (the bug)")
	assert_true(ConeAreaScript.in_cone_any(origin, dir, ConeAreaScript.body_sample_points(enemy), 6.0, half),
		"the whole-body test hits")


func test_ice_cone_plays_impact_at_sprite_on_lethal_tick() -> void:
	var spell: SpellData = load("res://resources/spells/ice_cone.tres")
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		spell.cone_range, spell.cone_angle_deg, spell.damage, spell.color, 0.0,
		ConeArea.PLAYER_LAYER, ConeArea.PLAYER_MASK, spell.cone_tick_interval,
		null, spell.enemy_death_frames, spell.cone_impact_frames)
	autoqfree(cone)
	var level: Node = get_tree().current_scene
	if level == null:
		level = cone.get_parent()

	var body: Node3D = _body_with_health(4)
	var sprite: Sprite3D = Sprite3D.new()
	sprite.name = "Sprite3D"
	sprite.position.y = 0.35
	body.add_child(sprite)
	add_child_autofree(body)
	body.global_position = Vector3(0, 0, -3)
	var health: Health = Health.of(body)
	health.take_damage(health.max_health - spell.damage)
	await wait_physics_frames(2)

	cone.apply_damage_tick()
	cone.apply_damage_tick()
	assert_true(health.is_dead())
	assert_same(health.death_frames, spell.enemy_death_frames)
	await get_tree().process_frame

	var impacts: Array[Node] = level.get_children().filter(func(child: Node) -> bool:
		return child is AnimatedSprite3D and child.sprite_frames == spell.cone_impact_frames)
	assert_eq(impacts.size(), 1, "the lethal tick plays a burst once")
	if impacts.size() != 1:
		for impact in impacts:
			impact.queue_free()
		return
	var burst: AnimatedSprite3D = impacts[0] as AnimatedSprite3D
	assert_almost_eq(burst.global_position, Vector3(0, 0.35, -2.84), Vector3.ONE * 0.001)
	assert_true(burst.is_playing())
	await get_tree().create_timer(0.4).timeout
	assert_false(is_instance_valid(burst), "the burst releases itself after playback")
