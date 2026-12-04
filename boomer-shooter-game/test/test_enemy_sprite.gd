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


func test_melee_chaser_resource_uses_orc_sprite() -> void:
	var d: EnemyData = load("res://resources/enemies/melee_chaser.tres")
	assert_not_null(d.sprite_texture, "melee chaser has a sprite")
	if d.sprite_texture != null:
		assert_eq(d.sprite_texture.resource_path, "res://assets/textures/enemies/orc_chaser.png")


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
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 1))
	enemy.tick_cooldowns(0.07)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 2))
	enemy.tick_cooldowns(0.11)
	assert_eq(sprite.texture, data.sprite_texture)
