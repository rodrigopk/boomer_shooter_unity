extends GutTest

## Tests that each enemy type shows its own art. All enemy types share
## enemy.tscn, so the per-type sprite comes from EnemyData.sprite_texture and
## is applied in _ready. An enemy without one keeps the scene's placeholder.

const EnemyScene = preload("res://scenes/enemies/enemy.tscn")
const EnemyDataScript = preload("res://scripts/data/enemy_data.gd")
const PLACEHOLDER: Texture2D = preload("res://icon.svg")


func _make_data(texture: Texture2D) -> EnemyData:
	var d := EnemyDataScript.new()
	d.display_name = "Test Enemy"
	d.max_health = 50
	d.move_speed = 3.0
	d.detection_range = 20.0
	d.sprite_texture = texture
	# patrol_axis_max_length left 0 so _ready skips the spawn raycast probe.
	return d


func _make_enemy(d: EnemyData) -> Enemy:
	var e := EnemyScene.instantiate() as Enemy
	e.data = d  # override the scene default before _ready runs
	add_child_autofree(e)
	return e


func _sprite_of(e: Enemy) -> Sprite3D:
	return e.get_node("Sprite3D") as Sprite3D


func test_enemy_shows_its_data_sprite_texture() -> void:
	var tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var e := _make_enemy(_make_data(tex))
	assert_eq(_sprite_of(e).texture, tex)


func test_enemy_without_sprite_texture_keeps_placeholder() -> void:
	var e := _make_enemy(_make_data(null))
	assert_eq(_sprite_of(e).texture, PLACEHOLDER)


func test_enemy_without_data_keeps_placeholder() -> void:
	var e := _make_enemy(null)
	assert_eq(_sprite_of(e).texture, PLACEHOLDER)


func test_lethal_firebolt_replaces_enemy_with_an_ash_billboard() -> void:
	await _assert_lethal_spell_plays_death(load("res://resources/spells/firebolt.tres"), true)


func test_lethal_lightning_replaces_enemy_with_an_ash_billboard() -> void:
	await _assert_lethal_spell_plays_death(load("res://resources/spells/lightning.tres"), false)


func test_ice_statue_waits_for_player_contact() -> void:
	await _assert_ice_statue_shatters(2, false)


func test_enemy_contact_during_freeze_shatters_after_freeze_finishes() -> void:
	await _assert_ice_statue_shatters(4, true)


func _make_contact_body(layer: int, where: Vector3, with_health: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	body.add_child(collider)
	if with_health:
		var health := Health.new()
		health.name = "Health"
		body.add_child(health)
	add_child_autofree(body)
	body.global_position = where
	return body


func _assert_ice_statue_shatters(actor_layer: int, early_contact: bool) -> void:
	watch_signals(EventBus)
	var shatter_audio: AudioStreamPlayer = AudioManager._ice_breaking_player
	shatter_audio.stop()
	var ice_cone: SpellData = load("res://resources/spells/ice_cone.tres")
	var frames: SpriteFrames = ice_cone.enemy_death_frames
	assert_not_null(frames)
	if frames == null:
		return
	var enemy := _make_enemy(_make_data(null))
	enemy.set_physics_process(false)
	var origin: Vector3 = enemy.global_position
	var level: Node = get_tree().current_scene
	if level == null:
		level = self
	var previous_children: Array[Node] = level.get_children()
	var cone: ConeArea = ConeArea.spawn(origin + Vector3.BACK * 2.0, Vector3.FORWARD,
		ice_cone.cone_range, ice_cone.cone_angle_deg, Health.of(enemy).current_health,
		ice_cone.color, 0.0, ConeArea.PLAYER_LAYER, ConeArea.PLAYER_MASK,
		ice_cone.cone_tick_interval, null, frames)
	autoqfree(cone)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if early_contact:
		_make_contact_body(actor_layer, origin)
		_make_contact_body(actor_layer, origin + Vector3.RIGHT * 0.2)
	cone.apply_damage_tick()
	cone.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(enemy))
	var statue: AnimatedSprite3D = _find_new_death_billboard(level, previous_children)
	assert_not_null(statue)
	if statue == null:
		return
	autoqfree(statue)
	assert_eq(statue.animation, &"death")
	assert_signal_not_emitted(EventBus, "frozen_enemy_shattered")
	assert_false(shatter_audio.playing, "freezing alone does not play the shatter sound")
	for clip: StringName in [&"death", &"shatter"]:
		assert_eq(frames.get_frame_count(clip), 1 if clip == &"death" else 3)
		for i: int in range(frames.get_frame_count(clip)):
			var image: Image = frames.get_frame_texture(clip, i).get_image()
			assert_eq(image.get_size(), Vector2i(128, 128))
			assert_false(image.is_invisible())
	if not early_contact:
		_make_contact_body(8, origin, false)
		var dead_actor := _make_contact_body(4, origin)
		Health.of(dead_actor).take_damage(Health.of(dead_actor).current_health)
		await wait_for_signal(statue.animation_finished, 1.0)
		assert_eq(statue.animation, &"death")
		assert_eq(statue.frame, 0)
		assert_false(statue.is_playing())
		# The contact body enters the trigger while still short of the visible ice.
		_make_contact_body(actor_layer, origin + Vector3.RIGHT * 1.1)
	await wait_for_signal(statue.animation_changed, 1.0)
	assert_eq(statue.animation, &"shatter")
	await get_tree().process_frame
	assert_true(shatter_audio.playing, "contact plays the shatter sound")
	await wait_for_signal(statue.tree_exited, 1.5)
	assert_false(is_instance_valid(statue))
	assert_signal_emit_count(EventBus, "frozen_enemy_shattered", 1)


func _assert_lethal_spell_plays_death(spell: SpellData, expect_fire_audio: bool) -> void:
	var frames: SpriteFrames = spell.enemy_death_frames
	assert_not_null(frames)
	if frames == null:
		return
	var enemy := _make_enemy(_make_data(null))
	enemy.set_physics_process(false)
	var health: Health = Health.of(enemy)
	var origin: Vector3 = _sprite_of(enemy).global_position
	var level: Node = get_tree().current_scene
	if level == null:
		level = self
	var previous_children: Array[Node] = level.get_children()

	health.take_damage(1)
	assert_null(health.death_frames)
	watch_signals(EventBus)
	var death_audio: AudioStreamPlayer = AudioManager._fire_death_player
	death_audio.stop()
	var bolt: Projectile = Projectile.spawn(spell.projectile_scene, origin + Vector3.BACK,
		Vector3.FORWARD, spell.projectile_speed, health.current_health,
		spell.color, null, -1, -1, frames, null, spell)
	autoqfree(bolt)
	await wait_for_signal(EventBus.enemy_died, 1.0)
	assert_signal_emit_count(EventBus, "enemy_died", 1)
	await get_tree().process_frame
	assert_false(is_instance_valid(enemy))
	assert_eq(death_audio.playing, expect_fire_audio, "only Firebolt plays the fire death cue")

	var remains: AnimatedSprite3D = _find_new_death_billboard(level, previous_children)
	assert_not_null(remains)
	if remains == null:
		return
	autoqfree(remains)
	assert_eq(remains.global_position, origin)
	assert_eq(remains.sprite_frames, frames)
	var frame_count: int = frames.get_frame_count(&"death")
	assert_eq(frame_count, 6)
	if expect_fire_audio:
		var animation_length: float = 0.0
		for i: int in range(frame_count):
			animation_length += frames.get_frame_duration(&"death", i)
		animation_length /= frames.get_animation_speed(&"death")
		assert_almost_eq(death_audio.stream.get_length(), animation_length, 0.001)
	for i: int in range(frame_count):
		var image: Image = frames.get_frame_texture(&"death", i).get_image()
		assert_eq(image.get_size(), Vector2i(128, 128))
		assert_false(image.is_invisible())
	await wait_for_signal(remains.animation_finished, 1.5)
	assert_eq(remains.frame, frame_count - 1)
	assert_false(remains.is_playing())


func _find_new_death_billboard(level: Node, previous_children: Array[Node]) -> AnimatedSprite3D:
	for child: Node in level.get_children():
		if child is AnimatedSprite3D and child not in previous_children:
			return child as AnimatedSprite3D
	return null


func test_nonlethal_fire_hit_does_not_animate_later_untyped_death() -> void:
	var firebolt: SpellData = load("res://resources/spells/firebolt.tres")
	var enemy := _make_enemy(_make_data(null))
	var health: Health = Health.of(enemy)
	health.take_damage(1, null, firebolt.enemy_death_frames)
	health.take_damage(health.current_health)
	assert_null(health.death_frames)
	assert_true(enemy.is_queued_for_deletion())


func test_melee_chaser_resource_uses_orc_sprite() -> void:
	var d: EnemyData = load("res://resources/enemies/melee_chaser.tres")
	assert_not_null(d.sprite_texture, "melee chaser has a sprite")
	if d.sprite_texture != null:
		assert_eq(d.sprite_texture.resource_path, "res://assets/textures/enemies/orc_chaser_v2.png")


func test_ranged_caster_resource_displays_its_sprite() -> void:
	var d: EnemyData = load("res://resources/enemies/ranged_caster.tres")
	var texture := _sprite_of(_make_enemy(d)).texture
	assert_eq(texture.resource_path, "res://assets/textures/enemies/ranged_caster.png")
	assert_eq(texture.get_size(), Vector2(128, 128))


func test_ranged_caster_aims_then_flashes_on_release() -> void:
	var data: EnemyData = load("res://resources/enemies/ranged_caster.tres")
	var enemy := _make_enemy(data)
	var target := Node3D.new()
	add_child_autofree(target)
	target.position.z = -5.0
	var sprite := _sprite_of(enemy)
	var frames := data.ranged_attack_frames
	watch_signals(EventBus)

	enemy.update_ranged_attack(target, 0.0)
	enemy._update_walk(data.strafe_speed, 0.1)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 0))
	enemy.update_ranged_attack(target, 0.10)
	assert_signal_not_emitted(EventBus, "enemy_attacked")
	enemy.update_ranged_attack(null, 0.0)
	assert_eq(sprite.texture, data.sprite_texture)

	enemy.update_ranged_attack(target, 0.0)
	enemy.update_ranged_attack(target, 0.10)
	assert_signal_not_emitted(EventBus, "enemy_attacked")
	enemy.update_ranged_attack(target, 0.09)
	assert_signal_emitted_with_parameters(EventBus, "enemy_attacked", [enemy, "ranged"])
	enemy._update_walk(data.strafe_speed, 0.1)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 1))
	enemy.tick_cooldowns(0.07)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 2))
	enemy.tick_cooldowns(0.11)
	assert_eq(sprite.texture, data.sprite_texture)


func test_goblin_archer_draws_cancels_and_releases_one_arrow() -> void:
	var data: EnemyData = load("res://resources/enemies/goblin_archer.tres")
	var enemy := _make_enemy(data)
	var sprite := _sprite_of(enemy)
	var frames := data.ranged_attack_frames
	var target := Node3D.new()
	add_child_autofree(target)
	target.position.z = -7.0
	watch_signals(EventBus)
	assert_eq(enemy.faction, Factions.Faction.GOBLINOID)
	assert_true(data.is_ranged())
	enemy.update_ranged_attack(target, 0.0)
	enemy._update_walk(data.strafe_speed, 0.1)
	assert_eq(sprite.texture, frames.get_frame_texture(&"windup", 0))
	enemy.update_ranged_attack(target, 0.11)
	assert_eq(sprite.texture, frames.get_frame_texture(&"windup", 1))
	enemy.update_ranged_attack(null, 0.0)
	assert_eq(sprite.texture, data.sprite_texture)
	enemy.update_ranged_attack(target, 0.0)
	enemy.update_ranged_attack(target, 0.42)
	assert_eq(sprite.texture, frames.get_frame_texture(&"windup", 2))
	assert_signal_not_emitted(EventBus, "enemy_attacked")
	enemy.update_ranged_attack(target, 0.02)
	enemy._update_walk(data.strafe_speed, 0.1)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 0))
	enemy.update_ranged_attack(target, 0.1)
	assert_signal_emit_count(EventBus, "enemy_attacked", 1)
	var arrow := get_tree().root.get_node_or_null("GoblinArrow") as Projectile
	assert_not_null(arrow)
	if arrow != null:
		autoqfree(arrow)
		assert_eq(arrow._source, enemy)
		assert_eq(arrow.global_position, enemy.global_position)
		assert_eq(arrow._damage, 8)
		assert_eq(arrow.collision_mask, 3)
		assert_eq(arrow.sprite.texture.resource_path, "res://assets/textures/enemies/goblin_arrow.png")
	enemy.tick_cooldowns(0.31)
	assert_eq(sprite.texture, data.sprite_texture)


func test_walk_cycles_advance_with_distance_and_stop_at_idle() -> void:
	for kind: String in ["melee_chaser", "goblin_archer", "ranged_caster"]:
		var data: EnemyData = load("res://resources/enemies/%s.tres" % kind)
		var enemy := _make_enemy(data)
		var sprite := _sprite_of(enemy)
		var frames := data.walk_frames
		assert_not_null(frames, kind)
		if frames == null:
			continue
		var step := 1.0 / frames.get_animation_speed(&"walk")
		enemy._update_walk(data.move_speed, step * 0.6)
		assert_eq(sprite.texture, frames.get_frame_texture(&"walk", 0))
		enemy._update_walk(data.move_speed * 0.5, step)
		assert_eq(sprite.texture, frames.get_frame_texture(&"walk", 1))
		enemy._update_walk(data.move_speed, step * 7.0)
		assert_eq(sprite.texture, frames.get_frame_texture(&"walk", 0))
		enemy._update_walk(0.0, step)
		assert_eq(sprite.texture, data.sprite_texture)
