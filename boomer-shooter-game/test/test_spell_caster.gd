extends GutTest

## Tests for the wand-driven SpellCaster (ADR-0023): projectile fire, held cone beam,
## charge spending, spent-wand fizzle, and aim drift. No mana — the wand owns charges.

const SpellCasterScript = preload("res://scenes/player/spell_caster.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")
const WandScript = preload("res://scripts/data/wand.gd")
const WandQualityScript = preload("res://scripts/data/wand_quality.gd")
const WeaponView = preload("res://scenes/ui/weapon_view.gd")
const ProjectileScene = preload("res://scenes/spells/projectile.tscn")

const Q = WandQualityScript.Quality

var _caster: SpellCaster


func before_each() -> void:
	_caster = SpellCasterScript.new()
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
	var s := SpellDataScript.new()
	s.display_name = "Firebolt"
	s.damage = 20
	s.cooldown = 0.4
	s.cast_type = SpellDataScript.CastType.PROJECTILE
	s.projectile_scene = ProjectileScene
	s.projectile_speed = 20.0
	return s


func _cone_spell() -> SpellData:
	var s := SpellDataScript.new()
	s.display_name = "Ice Cone"
	s.damage = 10
	s.cast_type = SpellDataScript.CastType.CONE
	s.cone_range = 6.0
	s.cone_angle_deg = 40.0
	s.cone_tick_interval = 0.5
	return s


# ── Wand assignment ───────────────────────────────────────────────────────────

func test_set_wand_emits_active_spell_changed() -> void:
	watch_signals(EventBus)
	var wand := WandScript.make(_projectile_spell(), Q.REGULAR, 30)
	_caster.set_wand(wand)
	assert_signal_emitted(EventBus, "active_spell_changed",
		"set_wand should announce the spell for the crosshair/viewmodel")
	assert_eq(_caster.active_wand(), wand, "active_wand returns the assigned wand")


# ── Projectile fire ───────────────────────────────────────────────────────────

func test_press_fire_projectile_spends_one_charge() -> void:
	var wand := WandScript.make(_projectile_spell(), Q.REGULAR, 30)
	_caster.set_wand(wand)
	watch_signals(EventBus)
	_caster.press_fire()
	assert_eq(wand.charges, 29, "firing a projectile spends one charge")
	assert_signal_emitted(EventBus, "wand_charges_changed", "charge change is broadcast")
	assert_gt(_caster._cooldown_remaining, 0.0, "the rate-of-fire cooldown starts")


func test_press_fire_blocked_during_cooldown() -> void:
	var wand := WandScript.make(_projectile_spell(), Q.REGULAR, 30)
	_caster.set_wand(wand)
	_caster.press_fire()  # fires → charges 29, cooldown running
	_caster.press_fire()  # blocked by cooldown
	assert_eq(wand.charges, 29, "a second shot during cooldown does not fire")


func test_press_fire_spent_wand_fizzles() -> void:
	var wand := WandScript.make(_projectile_spell(), Q.REGULAR, 0)
	_caster.set_wand(wand)
	watch_signals(EventBus)
	_caster.press_fire()
	assert_signal_emitted(EventBus, "spell_fizzled", "a spent wand fizzles")
	assert_signal_not_emitted(EventBus, "spell_cast", "no projectile is spawned")
	assert_eq(wand.charges, 0, "charges stay at zero")


func test_superior_wand_deals_more_damage_than_regular() -> void:
	# effective_damage feeds Projectile.spawn; here we just confirm the wand math the
	# caster relies on (the projectile damage path is covered in test_projectile).
	var spell := _projectile_spell()
	var regular := WandScript.make(spell, Q.REGULAR, 30)
	var superior := WandScript.make(spell, Q.SUPERIOR, 50)
	assert_gt(superior.effective_damage(), regular.effective_damage(),
		"Superior wand hits harder for the same spell")


# ── Cone beam ─────────────────────────────────────────────────────────────────

func test_drive_cone_starts_and_spends_a_charge() -> void:
	var wand := WandScript.make(_cone_spell(), Q.REGULAR, 30)
	_caster.set_wand(wand)
	watch_signals(EventBus)
	_caster.drive_cone(0.0, true)
	assert_eq(wand.charges, 29, "holding fire starts the beam and spends one charge")
	assert_signal_emitted(EventBus, "spell_cast", "beam start announces a cast")
	_caster.drive_cone(0.0, false)  # release → frees the cone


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

	_caster.set_wand(WandScript.make(_cone_spell(), Q.REGULAR, 5))
	_caster.drive_cone(0.0, true)
	var initial_tip: Vector2 = wand_view.get_global_transform_with_canvas() * wand_view.tip_position()
	var projected: Vector2 = camera.unproject_position(_caster._cone.global_position)
	assert_almost_eq(projected, initial_tip, Vector2.ONE * 0.01, "starts at the drawn tip")

	wand_view.position += Vector2(5, 14)
	_caster.drive_cone(0.0, true)
	projected = camera.unproject_position(_caster._cone.global_position)
	assert_almost_eq(projected, initial_tip + Vector2(5, 14), Vector2.ONE * 0.01,
		"the held spray tracks the tip as the wand moves")


func test_drive_cone_spends_one_charge_per_interval() -> void:
	var wand := WandScript.make(_cone_spell(), Q.REGULAR, 30)
	_caster.set_wand(wand)
	_caster.drive_cone(0.0, true)   # start → 29
	_caster.drive_cone(0.4, true)   # 0.4s < 0.5s → no tick
	assert_eq(wand.charges, 29, "no tick before the interval elapses")
	_caster.drive_cone(0.2, true)   # accum 0.6s ≥ 0.5s → tick → 28
	assert_eq(wand.charges, 28, "one charge per cone_tick_interval")
	_caster.drive_cone(0.0, false)


func test_drive_cone_release_stops_the_beam() -> void:
	var wand := WandScript.make(_cone_spell(), Q.REGULAR, 30)
	_caster.set_wand(wand)
	_caster.drive_cone(0.0, true)
	assert_not_null(_caster._cone, "beam exists while held")
	_caster.drive_cone(0.0, false)
	assert_null(_caster._cone, "releasing fire stops the beam")


func test_drive_cone_stops_when_wand_runs_dry() -> void:
	var wand := WandScript.make(_cone_spell(), Q.REGULAR, 1)
	_caster.set_wand(wand)
	_caster.drive_cone(0.0, true)  # start spends the last charge → spent → stop
	assert_eq(wand.charges, 0, "the last charge is spent")
	assert_null(_caster._cone, "the beam stops when the wand is spent")


# ── Aim drift (pure) ──────────────────────────────────────────────────────────

func test_drift_direction_zero_is_unchanged() -> void:
	var f := Vector3(0, 0, -1)
	assert_eq(SpellCasterScript.drift_direction(f, 0.0, 0.0), f,
		"zero drift (Regular/Superior) leaves aim unchanged")


func test_drift_direction_rotates_and_stays_normalized() -> void:
	var f := Vector3(0, 0, -1)
	var drifted: Vector3 = SpellCasterScript.drift_direction(f, deg_to_rad(10.0), deg_to_rad(5.0))
	assert_almost_eq(drifted.length(), 1.0, 0.001, "drifted aim stays a unit vector")
	assert_false(drifted.is_equal_approx(f), "non-zero drift changes the aim")
