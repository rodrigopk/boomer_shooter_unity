extends GutTest

## Tests for the visual bleeding that follows trap damage. It must never cost health.

const SPLASH := "res://assets/textures/blood/blood_splash.tres"
const SCREEN_BLOOD := "res://assets/textures/blood/screen_blood.png"

var _level: Node3D


## Walks at a fixed velocity with real physics, as enemies do.
class Walker extends CharacterBody3D:
	func _physics_process(delta: float) -> void:
		if not is_on_floor():
			velocity.y -= 9.8 * delta
		move_and_slide()


func before_each() -> void:
	_level = Node3D.new()
	add_child_autofree(_level)


func _add_shape(body: CollisionObject3D, shape: Shape3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


## A floor whose top passes through the origin, tilted about X by `slope` radians.
func _add_floor(slope: float = 0.0, layer: int = 1) -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = layer
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	_add_shape(ground, box)
	ground.rotation.x = slope
	ground.position = ground.basis.y * -0.5
	_level.add_child(ground)


## An enemy-shaped body, with its origin at its waist.
func _add_walker(at: Vector3 = Vector3(0, 0.92, 0)) -> Walker:
	var body := Walker.new()
	body.collision_layer = 4
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	_add_shape(body, capsule)
	var health := Health.new()
	health.name = "Health"
	body.add_child(health)
	body.position = at
	_level.add_child(body)
	return body


func _add_player() -> Walker:
	var body := _add_walker()
	body.set_physics_process(false)
	body.add_to_group("player")
	return body


func _hit(body: Node3D, damage: int = 10) -> void:
	var trap := Trap.new()
	trap.data = TrapData.new()
	trap.data.damage = damage
	trap.data.cycle_duration = 1.0
	trap.data.active_duration = 1.0
	_level.add_child(trap)
	trap.set_physics_process(false)
	trap.trigger()
	trap.strike(body)


func _prints() -> Array[Node]:
	return _level.get_children().filter(
		func(node: Node) -> bool: return node is BloodFootprint)


func _splashes() -> Array[Node]:
	return _level.get_children().filter(func(node: Node) -> bool:
		return node is AnimatedSprite3D and node.sprite_frames == load(SPLASH))


func _is_bleeding(body: Node3D) -> bool:
	var bleeding: Bleeding = Bleeding.of(body)
	return bleeding != null and not bleeding.is_queued_for_deletion()


func _overlays(body: Node3D) -> Array[Node]:
	return body.find_children("*", "CanvasLayer", true, false)


# ── when it bleeds ────────────────────────────────────────────────────────────

func test_trap_damage_starts_bleeding() -> void:
	var body := _add_walker()
	_hit(body)
	assert_true(_is_bleeding(body))


func test_no_damage_means_no_bleeding() -> void:
	var body := _add_walker()
	_hit(body, 0)
	assert_false(_is_bleeding(body))
	var dead := _add_walker()
	Health.of(dead).take_damage(1000)
	_hit(dead)
	assert_false(_is_bleeding(dead))
	assert_eq(_splashes().size(), 0)


func test_bleeding_lasts_two_seconds_and_costs_no_health() -> void:
	var body := _add_walker()
	_hit(body)
	var bleeding := Bleeding.of(body)
	assert_not_null(bleeding)
	if bleeding == null:
		return
	bleeding.advance(1.9)
	assert_true(_is_bleeding(body))
	bleeding.advance(0.2)
	assert_false(_is_bleeding(body))
	assert_eq(Health.of(body).current_health, 90, "only the trap hit itself costs health")


func test_another_hit_refreshes_instead_of_stacking() -> void:
	var body := _add_player()
	_hit(body)
	var bleeding := Bleeding.of(body)
	assert_not_null(bleeding)
	if bleeding == null:
		return
	bleeding.advance(1.5)
	_hit(body)
	assert_same(Bleeding.of(body), bleeding)
	assert_eq(_overlays(body).size(), 1)
	bleeding.advance(1.5)
	assert_true(_is_bleeding(body), "two full seconds from the latest hit")
	bleeding.advance(0.6)
	assert_false(_is_bleeding(body))


func test_hit_after_expiry_in_the_same_frame_bleeds_again() -> void:
	var body := _add_player()
	_hit(body)
	var bleeding := Bleeding.of(body)
	assert_not_null(bleeding)
	if bleeding == null:
		return
	bleeding.advance(5.0)
	_hit(body)
	assert_true(_is_bleeding(body))


# ── player: blood at the screen edges ─────────────────────────────────────────

func test_player_gets_an_overlay_below_the_hud_that_fades() -> void:
	var player := _add_player()
	_hit(player)
	var overlays := _overlays(player)
	assert_eq(overlays.size(), 1)
	if overlays.is_empty():
		return
	assert_lt((overlays[0] as CanvasLayer).layer, 1, "the HUD is on layer 1")
	var bleeding := Bleeding.of(player)
	assert_eq(bleeding.overlay_opacity(), 1.0)
	bleeding.advance(1.5)
	assert_between(bleeding.overlay_opacity(), 0.01, 0.99)
	bleeding.advance(0.6)
	await wait_process_frames(2)
	assert_eq(_overlays(player).size(), 0)


func test_player_leaves_no_footprints() -> void:
	_add_floor()
	var player := _add_walker()
	player.add_to_group("player")
	player.velocity.z = -6.0
	await wait_physics_frames(3)
	_hit(player)
	assert_true(_is_bleeding(player))
	await wait_physics_frames(30)
	assert_eq(_prints().size(), 0)


func test_enemy_gets_no_overlay() -> void:
	var body := _add_walker()
	_hit(body)
	assert_true(_is_bleeding(body))
	assert_eq(_overlays(body).size(), 0)


func test_overlay_art_keeps_crosshair_and_hud_clear() -> void:
	var image: Image = (load(SCREEN_BLOOD) as Texture2D).get_image()
	assert_eq(image.get_size(), Vector2i(640, 360))
	var hud: Dictionary[String, Rect2i] = {
		"crosshair and play area": Rect2i(160, 80, 320, 160),
		"portrait and health": Rect2i(0, 280, 240, 80),
		"spell and level": Rect2i(490, 262, 150, 98),
		"spell icon": Rect2i(480, 8, 48, 48),
	}
	for area: String in hud:
		assert_true(image.get_region(hud[area]).is_invisible(), area)
	assert_false(image.is_invisible())


# ── enemy: footprints ─────────────────────────────────────────────────────────

func test_moving_enemy_leaves_alternating_prints_spaced_by_distance() -> void:
	_add_floor()
	var body := _add_walker()
	body.velocity.z = -6.0
	await wait_physics_frames(5)
	var from: float = body.position.z
	_hit(body)
	await wait_physics_frames(45)
	var prints := _prints()
	var travelled: float = from - body.position.z
	assert_gt(prints.size(), 3)
	assert_almost_eq(float(prints.size()), travelled / Bleeding.STRIDE, 1.01)
	for i: int in range(1, prints.size()):
		var gap: Vector3 = prints[i].global_position - prints[i - 1].global_position
		assert_almost_eq(-gap.z, Bleeding.STRIDE, 0.12)
		assert_ne(prints[i].flip_h, prints[i - 1].flip_h, "left and right alternate")
		assert_lt(prints[i].position.x * prints[i - 1].position.x, 0.0, "either side of the path")
	for footprint: BloodFootprint in prints:
		assert_almost_eq(footprint.global_position.y, 0.0, 0.03)
		assert_almost_eq(footprint.global_basis.z, Vector3.UP, Vector3.ONE * 0.001)
		assert_almost_eq(footprint.global_basis.y, Vector3.FORWARD, Vector3.ONE * 0.001)
		# The left boot (unmirrored) lands left of someone walking towards -Z.
		assert_eq(footprint.flip_h, footprint.position.x > 0.0)


func test_prints_lie_flat_on_ramps() -> void:
	var slope: float = deg_to_rad(20.0)
	_add_floor(slope)
	var body := _add_walker(Vector3(0, 1.1, 0))
	await wait_physics_frames(25)
	body.velocity.z = 4.0
	_hit(body)
	await wait_physics_frames(40)
	var up := Vector3.UP.rotated(Vector3.RIGHT, slope)
	assert_gt(_prints().size(), 0)
	for footprint: BloodFootprint in _prints():
		assert_almost_eq(footprint.global_basis.z, up, Vector3.ONE * 0.01)
		assert_almost_eq(footprint.global_position.dot(up), 0.0, 0.03)


func test_stationary_enemy_leaves_no_prints() -> void:
	_add_floor()
	var body := _add_walker()
	await wait_physics_frames(5)
	_hit(body)
	assert_true(_is_bleeding(body))
	await wait_physics_frames(30)
	assert_eq(_prints().size(), 0)


func test_airborne_enemy_leaves_no_prints() -> void:
	_add_floor()
	# High enough to stay airborne throughout, low enough for a floor ray to matter.
	var body := _add_walker(Vector3(0, 1.4, 0))
	body.velocity = Vector3(6.0, 3.0, 0)
	await wait_physics_frames(1)
	_hit(body)
	assert_true(_is_bleeding(body))
	await wait_physics_frames(25)
	assert_false(body.is_on_floor())
	assert_eq(_prints().size(), 0)


func test_prints_only_land_on_world_geometry() -> void:
	_add_floor(0.0, 4)
	var body := _add_walker()
	body.collision_mask = 5
	body.velocity.z = -6.0
	await wait_physics_frames(5)
	_hit(body)
	assert_true(_is_bleeding(body))
	await wait_physics_frames(20)
	assert_true(body.is_on_floor())
	assert_eq(_prints().size(), 0)


func test_prints_outlive_the_enemy_then_fade_and_free_themselves() -> void:
	_add_floor()
	var body := _add_walker()
	body.velocity.z = -6.0
	await wait_physics_frames(5)
	_hit(body)
	await wait_physics_frames(20)
	body.free()
	assert_gt(_prints().size(), 0)
	if _prints().is_empty():
		return
	var footprint := _prints()[0] as BloodFootprint
	footprint.set_process(false)
	footprint.advance(BloodFootprint.HOLD + BloodFootprint.FADE * 0.5)
	assert_between(footprint.modulate.a, 0.1, 0.9)
	footprint.advance(BloodFootprint.FADE)
	assert_true(footprint.is_queued_for_deletion())


# ── kills ─────────────────────────────────────────────────────────────────────

func test_killing_an_enemy_splashes_once_instead_of_bleeding() -> void:
	var body := _add_walker()
	_hit(body, 1000)
	await wait_process_frames(2)
	assert_eq(_splashes().size(), 1)
	assert_false(_is_bleeding(body))


func test_killing_the_player_shows_the_overlay_without_a_splash() -> void:
	var player := _add_player()
	_hit(player, 1000)
	await wait_process_frames(2)
	assert_eq(_splashes().size(), 0)
	assert_eq(_overlays(player).size(), 1)


# ── art ───────────────────────────────────────────────────────────────────────

func test_every_splash_frame_is_visible() -> void:
	var frames := load(SPLASH) as SpriteFrames
	assert_false(frames.get_animation_loop(&"impact"))
	assert_eq(frames.get_frame_count(&"impact"), 6)
	for i: int in frames.get_frame_count(&"impact"):
		var texture := frames.get_frame_texture(&"impact", i) as AtlasTexture
		var cell: Image = texture.atlas.get_image().get_region(Rect2i(texture.region))
		assert_false(cell.is_invisible(), "frame %d" % i)
