extends GutTest

## Tests for SpellCaster (ADR-0034): bolts, the held cone, the shared recovery timer,
## and level-based aim drift.

const WeaponView = preload("res://scenes/ui/weapon_view.gd")
const ProjectileScene = preload("res://scenes/spells/projectile.tscn")

var _caster: SpellCaster


func before_each() -> void:
	_caster = SpellCaster.new()
	var muzzle := Node3D.new()
	_caster.add_child(muzzle)
	_caster.muzzle = muzzle
	add_child_autofree(_caster)


func after_each() -> void:
	# Free any projectiles/cones the caster spawned into the scene-tree root.
	for child in get_tree().root.get_children():
		if child is Projectile or child is ConeArea:
			child.free()


func _projectile_spell() -> SpellData:
	var s := SpellData.new()
	s.display_name = "Firebolt"
	s.damage = 20
	s.cooldown = 0.4
	s.cast_type = SpellData.CastType.PROJECTILE
	s.projectile_scene = ProjectileScene
	s.projectile_speed = 20.0
	return s


func _cast_count() -> int:
	return get_signal_emit_count(EventBus, "spell_cast")


## A tough target straight ahead. Returns its Health so tests can count damage ticks.
func _add_target() -> Health:
	var body := StaticBody3D.new()
	body.collision_layer = 4
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 4, 1)
	shape.shape = box
	body.add_child(shape)
	var health := Health.new()
	health.name = "Health"
	health.max_health = 1000
	body.add_child(health)
	add_child_autofree(body)
	body.global_position = Vector3(0, 0, -3)
	return health


func _cone_spell() -> SpellData:
	var s := SpellData.new()
	s.display_name = "Ice Cone"
	s.damage = 10
	s.cast_type = SpellData.CastType.CONE
	s.cone_range = 6.0
	s.cone_angle_deg = 40.0
	s.cone_tick_interval = 0.5
	return s


# ── Bolts ─────────────────────────────────────────────────────────────────────

func test_bolts_are_limited_only_by_fire_rate() -> void:
	_caster.set_progress(SpellProgress.make(_projectile_spell()))
	watch_signals(EventBus)
	for i: int in range(60):
		_caster.press_fire()
		_caster.press_fire()  # still recovering
		_caster.advance(0.41, false)
	assert_eq(_cast_count(), 60, "one bolt per recovery, with no ammunition limit")


func test_nothing_fires_without_a_spell() -> void:
	watch_signals(EventBus)
	_caster.press_fire()
	_caster.advance(0.1, true)
	assert_signal_not_emitted(EventBus, "spell_cast")


func test_switching_spells_does_not_skip_recovery() -> void:
	_caster.set_progress(SpellProgress.make(_projectile_spell()))
	watch_signals(EventBus)
	_caster.press_fire()
	_caster.set_progress(SpellProgress.make(_projectile_spell()))
	_caster.press_fire()
	assert_eq(_cast_count(), 1)


func test_bolt_damage_does_not_change_with_level() -> void:
	for xp: int in [0, 700]:
		_caster.set_progress(SpellProgress.make(_projectile_spell(), xp))
		_caster.press_fire()
		_caster.advance(1.0, false)
	var bolts: Array = get_tree().root.get_children().filter(
		func(n: Node) -> bool: return n is Projectile)
	assert_eq(bolts.map(func(b: Projectile) -> int: return b._damage), [20, 20])


func test_top_level_bolts_fly_true_and_level_one_bolts_stray_within_drift() -> void:
	seed(1)
	var strayed: bool = false
	for xp: int in [0, 700]:
		_caster.set_progress(SpellProgress.make(_projectile_spell(), xp))
		for i: int in range(20):
			_caster.press_fire()
			_caster.advance(1.0, false)
			var bolt: Projectile = get_tree().root.get_child(-1) as Projectile
			var yaw: float = absf(atan2(bolt._direction.x, -bolt._direction.z))
			if xp == 700:
				assert_almost_eq(yaw, 0.0, 0.0001)
			else:
				assert_lt(yaw, deg_to_rad(8.01))
				strayed = strayed or yaw > deg_to_rad(1.0)
	assert_true(strayed)


# ── Held cone ─────────────────────────────────────────────────────────────────

func test_held_cone_damages_once_per_interval() -> void:
	var target: Health = _add_target()
	await wait_physics_frames(2)
	_caster.set_progress(SpellProgress.make(_cone_spell(), 700))
	_caster.advance(0.0, true)
	assert_eq(target.current_health, 990, "the first tick is immediate")
	_caster.advance(0.4, true)
	assert_eq(target.current_health, 990)
	_caster.advance(0.2, true)
	assert_eq(target.current_health, 980)


func test_tapping_the_cone_deals_no_more_than_holding_it() -> void:
	var target: Health = _add_target()
	await wait_physics_frames(2)
	_caster.set_progress(SpellProgress.make(_cone_spell(), 700))
	for i: int in range(8):
		_caster.advance(0.03, true)
		_caster.advance(0.03, false)
	assert_eq(target.current_health, 990, "taps within one interval share one tick")


func test_releasing_or_switching_stops_the_cone() -> void:
	_caster.set_progress(SpellProgress.make(_cone_spell()))
	_caster.advance(0.0, true)
	assert_not_null(_caster._cone)
	_caster.advance(0.0, false)
	assert_null(_caster._cone, "released")
	_caster.advance(0.0, true)
	_caster.set_progress(SpellProgress.make(_projectile_spell()))
	assert_null(_caster._cone, "switched")


func test_cone_sways_sideways_at_level_one_and_is_steady_at_the_top() -> void:
	seed(1)
	var spell := _cone_spell()
	spell.drift_multiplier = 2.5
	for xp: int in [0, 700]:
		_caster.set_progress(SpellProgress.make(spell, xp))
		var widest: float = 0.0
		for i: int in range(60):
			_caster.advance(0.1, true)
			var forward: Vector3 = -_caster._cone.global_basis.z
			widest = maxf(widest, absf(atan2(forward.x, -forward.z)))
			assert_almost_eq(asin(forward.y), -SpellCaster.CONE_PITCH_DOWN, 0.001, "sideways only")
		if xp == 700:
			assert_almost_eq(widest, 0.0, 0.001)
		else:
			assert_between(widest, deg_to_rad(5.0), deg_to_rad(20.01))


func test_held_cone_follows_the_drawn_wand_tip() -> void:
	var player := CharacterBody3D.new()
	add_child_autofree(player)
	_caster.reparent(player)
	var camera := Camera3D.new()
	player.add_child(camera)
	_caster.muzzle = camera

	var wand_view: WeaponView = WeaponView.new()
	wand_view.player_body = player
	wand_view.position = Vector2(220, 260)
	add_child_autofree(wand_view)

	_caster.set_progress(SpellProgress.make(_cone_spell()))
	_caster.advance(0.0, true)
	var initial_tip: Vector2 = wand_view.get_global_transform_with_canvas() * wand_view.tip_position()
	var projected: Vector2 = camera.unproject_position(_caster._cone.global_position)
	assert_almost_eq(projected, initial_tip, Vector2.ONE * 0.01, "starts at the drawn tip")

	wand_view.position += Vector2(5, 14)
	_caster.advance(0.0, true)
	projected = camera.unproject_position(_caster._cone.global_position)
	assert_almost_eq(projected, initial_tip + Vector2(5, 14), Vector2.ONE * 0.01,
		"the held spray tracks the tip as the wand moves")


# ── Aim drift (pure) ──────────────────────────────────────────────────────────

func test_drift_direction_zero_is_unchanged() -> void:
	var f := Vector3(0, 0, -1)
	assert_eq(SpellCaster.drift_direction(f, 0.0, 0.0), f,
		"zero drift leaves aim unchanged")


func test_drift_direction_rotates_and_stays_normalized() -> void:
	var f := Vector3(0, 0, -1)
	var drifted: Vector3 = SpellCaster.drift_direction(f, deg_to_rad(10.0), deg_to_rad(5.0))
	assert_almost_eq(drifted.length(), 1.0, 0.001, "drifted aim stays a unit vector")
	assert_false(drifted.is_equal_approx(f), "non-zero drift changes the aim")
