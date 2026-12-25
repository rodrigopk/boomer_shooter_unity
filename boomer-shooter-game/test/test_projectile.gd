extends GutTest

const ProjectileScript = preload("res://scenes/spells/projectile.gd")

func test_launch_sets_direction_speed_damage() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	p.launch(Vector3(1, 0, 0), 20.0, 25)
	assert_eq(p._direction, Vector3(1, 0, 0), "direction should be set")
	assert_eq(p._speed, 20.0, "speed should be set")
	assert_eq(p._damage, 25, "damage should be set")
	assert_true(p._launched, "_launched flag should be true")

func test_launch_normalizes_direction() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	p.launch(Vector3(2, 0, 0), 10.0, 5)
	# Direction should be normalized (length ~1.0)
	assert_almost_eq(p._direction.length(), 1.0, 0.001, "direction should be normalized")

func test_physics_process_advances_position() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	p.launch(Vector3(0, 0, -1), 10.0, 5)
	var start_z: float = p.global_position.z
	p._physics_process(0.1)
	# After 0.1s at speed 10 in -Z direction: should move -1.0 on Z
	assert_almost_eq(p.global_position.z, start_z - 1.0, 0.01, "projectile should advance in direction")

func test_before_launch_physics_process_does_not_move() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	var start_pos: Vector3 = p.global_position
	p._physics_process(0.1)  # Not launched yet
	assert_eq(p.global_position, start_pos, "unlaunched projectile should not move")


# ── Projectile.spawn() factory (ADR-0020) ─────────────────────────────────────

# Builds a PackedScene wrapping the projectile script so spawn() can instantiate it.
func _make_projectile_scene() -> PackedScene:
	var proj := ProjectileScript.new()
	var scene := PackedScene.new()
	scene.pack(proj)
	proj.free()
	return scene


func test_spawn_returns_positioned_and_launched_projectile() -> void:
	var scene := _make_projectile_scene()
	var p = ProjectileScript.spawn(scene, Vector3(0, 1, 0), Vector3(0, 0, -1), 10.0, 7)
	assert_not_null(p, "spawn should return a projectile instance")
	assert_eq(p.global_position, Vector3(0, 1, 0), "projectile should spawn at the given position")
	assert_eq(p._speed, 10.0, "spawn should launch with the given speed")
	assert_eq(p._damage, 7, "spawn should launch with the given damage")
	assert_almost_eq(p._direction.length(), 1.0, 0.001, "spawn should launch with a normalized direction")
	assert_true(p._launched, "spawned projectile should be launched")
	p.queue_free()


func test_spawn_keeps_scene_collision_layers_by_default() -> void:
	var scene := _make_projectile_scene()
	var p = ProjectileScript.spawn(scene, Vector3.ZERO, Vector3(0, 0, -1), 10.0, 5)
	assert_eq(p.collision_layer, 1, "no override keeps the scene's own layer")
	p.queue_free()


func test_spawn_applies_layer_and_mask_overrides() -> void:
	# Enemies firing a player spell must use the enemy-projectile layers (ADR-0010),
	# otherwise the bolt hits the caster itself.
	var scene := _make_projectile_scene()
	var p = ProjectileScript.spawn(scene, Vector3.ZERO, Vector3(0, 0, -1), 10.0, 5,
		Color.WHITE, null, 16, 3)
	assert_eq(p.collision_layer, 16)
	assert_eq(p.collision_mask, 3)
	p.queue_free()


func test_spawn_with_null_scene_returns_null() -> void:
	assert_null(
		ProjectileScript.spawn(null, Vector3.ZERO, Vector3(0, 0, -1), 10.0, 5),
		"spawn should return null when given a null scene"
	)


# ── Sprite tint, glow texture & pulse (billboard projectile) ──────────────────

func test_set_tint_colors_the_wired_sprite() -> void:
	var p := ProjectileScript.new()
	add_child_autofree(p)
	var s := Sprite3D.new()
	p.add_child(s)
	p.sprite = s
	p.set_tint(Color.RED)
	assert_eq(s.modulate, Color.RED, "set_tint should modulate the wired sprite")


func test_set_tint_is_safe_noop_without_a_sprite() -> void:
	# Enemy projectiles wire no sprite; set_tint must not error.
	var p := ProjectileScript.new()
	add_child_autofree(p)
	p.set_tint(Color.RED)
	assert_null(p.sprite, "no sprite wired => tint is a no-op, nothing to assert beyond no crash")


func test_make_glow_texture_returns_sized_texture() -> void:
	var tex: ImageTexture = ProjectileScript.make_glow_texture(16)
	assert_not_null(tex, "glow texture should be created")
	assert_eq(tex.get_width(), 16, "glow texture width should match the requested size")
	assert_eq(tex.get_height(), 16, "glow texture height should match the requested size")


func test_pulse_scale_is_unit_at_time_zero() -> void:
	assert_almost_eq(ProjectileScript.pulse_scale(0.0, 8.0, 0.12), 1.0, 0.0001, "pulse starts at 1.0")


func test_pulse_scale_stays_within_amount_bounds() -> void:
	# Sample across a full cycle; values must stay in [1-amount, 1+amount].
	var amount: float = 0.12
	for i in 20:
		var v: float = ProjectileScript.pulse_scale(float(i) * 0.1, 8.0, amount)
		assert_between(v, 1.0 - amount, 1.0 + amount, "pulse scale should stay within ±amount")


func test_firebolt_impact_plays_once_and_expires() -> void:
	var spell: SpellData = load("res://resources/spells/firebolt.tres")
	var impact_audio: AudioStreamPlayer = AudioManager._firebolt_impact_player
	impact_audio.stop()
	var bolt: Projectile = ProjectileScript.spawn(spell.projectile_scene,
		Vector3(0, 1, 0), Vector3.FORWARD, 0.0, spell.damage,
		spell.color, null, -1, -1, spell.enemy_death_frames, spell.projectile_impact_frames, spell)
	var level: Node = get_tree().current_scene
	if level == null:
		level = bolt.get_parent()
	var target: StaticBody3D = StaticBody3D.new()
	var health: Health = Health.new()
	health.name = "Health"
	target.add_child(health)
	add_child_autofree(target)

	watch_signals(EventBus)
	assert_false(impact_audio.playing, "launching the spell does not play its hit sound")
	bolt.body_entered.emit(target)
	bolt.body_entered.emit(target)
	assert_eq(health.current_health, health.max_health - spell.damage)
	assert_signal_emit_count(EventBus, "spell_projectile_hit", 1)
	assert_true(impact_audio.playing, "Firebolt damage plays the flames sound")
	await get_tree().process_frame

	var burst: AnimatedSprite3D = level.get_node_or_null("SpellImpact") as AnimatedSprite3D
	assert_not_null(burst, "the effect should outlive the projectile")
	if burst == null:
		return
	assert_same(burst.sprite_frames, spell.projectile_impact_frames)
	assert_true(burst.is_playing())
	assert_almost_eq(burst.global_position, Vector3(0, 1, 0.12), Vector3.ONE * 0.001)
	await get_tree().create_timer(0.4).timeout
	assert_false(is_instance_valid(burst), "the effect should free itself after playing")


func test_lightning_impact_stays_in_front_of_thin_csg_wall() -> void:
	var spell: SpellData = load("res://resources/spells/lightning.tres")
	var wall: CSGBox3D = CSGBox3D.new()
	wall.size = Vector3(2.0, 2.0, 0.02)
	wall.position = Vector3(0, 1, -1)
	wall.use_collision = true
	add_child_autofree(wall)
	# CSG builds its collision mesh after entering the scene tree.
	await wait_physics_frames(3)
	var bolt: Projectile = ProjectileScript.spawn(spell.projectile_scene,
		Vector3(0, 1, 0), Vector3.FORWARD, spell.projectile_speed, spell.damage,
		spell.color, null, -1, -1, spell.enemy_death_frames, spell.projectile_impact_frames)
	var level: Node = get_tree().current_scene
	if level == null:
		level = bolt.get_parent()

	await wait_physics_frames(5)

	assert_false(is_instance_valid(bolt), "Lightning should stop at the wall")
	var burst: AnimatedSprite3D = level.get_node_or_null("SpellImpact") as AnimatedSprite3D
	assert_not_null(burst, "the wall hit should play Lightning's impact animation")
	if burst != null:
		assert_same(burst.sprite_frames, spell.projectile_impact_frames)
		assert_almost_eq(burst.global_position.z, -0.87, 0.01, "burst is in front of the wall")
		burst.queue_free()


func test_bolt_without_impact_art_cannot_tunnel_through_a_thin_door() -> void:
	# A 0.3 m door, like the level doors. At 40 m/s a bolt moves 0.67 m per physics
	# tick, so overlap checks alone land either side of the door and miss it.
	var door: CSGBox3D = CSGBox3D.new()
	door.size = Vector3(2.0, 2.0, 0.3)
	door.position = Vector3(0, 1, -1)
	door.use_collision = true
	add_child_autofree(door)
	await wait_physics_frames(3)
	var bolt: Projectile = ProjectileScript.spawn(load("res://scenes/spells/projectile.tscn"),
		Vector3(0, 1, 0), Vector3.FORWARD, 40.0, 10)
	await wait_physics_frames(6)
	var stopped: bool = not is_instance_valid(bolt) or bolt.is_queued_for_deletion()
	if not stopped:
		bolt.queue_free()
	assert_true(stopped, "the door should stop a bolt that has no impact animation")
