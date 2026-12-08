extends GutTest

const ConeAreaScript = preload("res://scenes/spells/cone_area.gd")
const HealthScript = preload("res://scripts/components/health.gd")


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


func test_one_tick_hits_both_edges_and_leaves_outside_targets_alone() -> void:
	var left: Node3D = _body_with_health(4)
	var right: Node3D = _body_with_health(4)
	var outside: Node3D = _body_with_health(4)
	var far: Node3D = _body_with_health(4)
	var friendly: Node3D = _body_with_health(2)
	for body: Node3D in [left, right, outside, far, friendly]:
		add_child_autofree(body)
	left.position = Vector3(-1.4, 0, -3)
	right.position = Vector3(1.4, 0, -3)
	outside.position = Vector3(2, 0, -3)
	far.position = Vector3(0, 0, -7)
	friendly.position = Vector3(0, 0, -3)
	await wait_physics_frames(2)

	# The first tick happens immediately after spawn. Both edge targets have
	# centers outside the cone, but their collision boxes clip its sides.
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10)
	autoqfree(cone)
	cone.apply_damage_tick()

	assert_eq(Health.of(left).current_health, 90, "left edge")
	assert_eq(Health.of(right).current_health, 90, "right edge")
	assert_eq(Health.of(outside).current_health, 100, "outside the spread")
	assert_eq(Health.of(far).current_health, 100, "outside the range")
	assert_eq(Health.of(friendly).current_health, 100, "outside the collision mask")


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


func test_player_framed_cone_hits_enemy_it_visibly_covers() -> void:
	var body := _body_with_health(4)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	(body.get_child(0) as CollisionShape3D).shape = capsule
	add_child_autofree(body)
	body.global_position = Vector3(0, 0.9, -2.5)
	var eye := Vector3(0, 1.6, 0)
	var aim: Vector3 = (body.global_position - eye).normalized()
	var right: Vector3 = aim.cross(Vector3.UP).normalized()
	var dir: Vector3 = aim.rotated(right, -SpellCaster.CONE_PITCH_DOWN)
	var origin: Vector3 = eye + Vector3.DOWN * SpellCaster.CONE_ORIGIN_DROP \
		+ aim * SpellCaster.CONE_ORIGIN_FORWARD + right * SpellCaster.CONE_ORIGIN_RIGHT
	await wait_physics_frames(2)

	var cone: ConeArea = ConeAreaScript.spawn(origin, dir, 6.0, 40.0, 10)
	autoqfree(cone)
	cone.apply_damage_tick()
	assert_eq(Health.of(body).current_health, 90, "the downward spray catches the legs")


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
