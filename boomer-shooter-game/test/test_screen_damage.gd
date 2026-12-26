extends GutTest

## The player's screen-edge damage effects (ADR-0036). They must never cost health.

const CUT := Health.DamageKind.CUT
const SHOCK := Health.DamageKind.SHOCK
const IMPACT := Health.DamageKind.IMPACT

var _player: Player
var _health: Health
var _screen: ScreenDamage


func before_each() -> void:
	_player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(_player)
	_player.set_physics_process(false)
	_health = Health.of(_player)
	_screen = _player.get_node_or_null("ScreenDamage") as ScreenDamage
	if _screen == null:
		_screen = autofree(ScreenDamage.new())
	_screen.set_process(false)


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _hurt(amount: int, kind: Health.DamageKind = CUT) -> void:
	_health.take_damage(amount, null, null, kind)


## Every effect on screen, as [kind, heavy].
func _showing() -> Array:
	var found: Array = []
	for kind: Health.DamageKind in [CUT, SHOCK, IMPACT]:
		for heavy: bool in [false, true]:
			if _screen.opacity(kind, heavy) > 0.0:
				found.append([kind, heavy])
	return found


# ── strength ──────────────────────────────────────────────────────────────────

func test_twenty_hp_is_where_a_hit_becomes_heavy() -> void:
	assert_false(ScreenDamage.is_heavy(19))
	assert_true(ScreenDamage.is_heavy(20))


func test_nothing_shows_before_a_hit_or_for_healing_or_blocked_damage() -> void:
	assert_eq(_showing(), [])
	_hurt(0)
	_health.current_health = 50
	_health.heal(10)
	assert_eq(_showing(), [])
	_hurt(5)
	assert_eq(_showing(), [[CUT, false]])


func test_light_hit_lasts_one_second_and_fades_for_the_last_half() -> void:
	_hurt(10)
	var full: float = _screen.opacity(CUT, false)
	assert_eq(full, 1.0)
	_screen.advance(0.5)
	assert_almost_eq(_screen.opacity(CUT, false), full, 0.001)
	_screen.advance(0.25)
	assert_almost_eq(_screen.opacity(CUT, false), full * 0.5, 0.001)
	_screen.advance(0.25)
	assert_eq(_showing(), [])


func test_heavy_hit_lasts_two_seconds_and_fades_for_the_last_one() -> void:
	_hurt(35)
	assert_eq(_showing(), [[CUT, true]])
	_screen.advance(1.0)
	assert_almost_eq(_screen.opacity(CUT, true), 1.0, 0.001)
	_screen.advance(0.5)
	assert_almost_eq(_screen.opacity(CUT, true), 0.5, 0.001)
	_screen.advance(0.5)
	assert_eq(_showing(), [])


func test_light_shock_and_impact_are_the_heavy_art_at_sixty_percent() -> void:
	for kind: Health.DamageKind in [SHOCK, IMPACT]:
		_hurt(10, kind)
		assert_almost_eq(_screen.opacity(kind, false), 0.6, 0.001)
		_hurt(20, kind)
		assert_almost_eq(_screen.opacity(kind, true), 1.0, 0.001)
		assert_not_null(ScreenDamage.texture_for(kind, true))
		assert_same(ScreenDamage.texture_for(kind, false), ScreenDamage.texture_for(kind, true))


# ── overlapping hits ──────────────────────────────────────────────────────────

func test_the_same_kind_again_restarts_its_time() -> void:
	_hurt(10)
	_screen.advance(0.9)
	_hurt(10)
	assert_almost_eq(_screen.opacity(CUT, false), 1.0, 0.001)


func test_a_light_hit_neither_weakens_nor_extends_a_heavy_one() -> void:
	_hurt(35)
	_screen.advance(1.5)
	_hurt(10)
	assert_almost_eq(_screen.opacity(CUT, true), 0.5, 0.001)
	_screen.advance(0.5)
	assert_eq(_showing(), [[CUT, false]], "the light hit still gets its full second")


func test_light_blood_is_part_of_the_heavy_image() -> void:
	# So a light hit on top of a heavy one adds no clutter and never seems to thin it.
	if ScreenDamage.texture_for(CUT, false) == null:
		fail_test("no light image")
		return
	var light: Image = ScreenDamage.texture_for(CUT, false).get_image()
	var heavy: Image = ScreenDamage.texture_for(CUT, true).get_image()
	var counts := Vector2i.ZERO
	var strays: int = 0
	for y: int in 360:
		for x: int in 640:
			var pixel: Color = light.get_pixel(x, y)
			counts.y += int(heavy.get_pixel(x, y).a > 0.0)
			if pixel.a > 0.0:
				counts.x += 1
				strays += int(pixel != heavy.get_pixel(x, y))
	assert_eq(strays, 0)
	assert_between(float(counts.x) / counts.y, 0.2, 0.45)


func test_different_kinds_show_together() -> void:
	_hurt(10)
	_hurt(10, SHOCK)
	_hurt(20, IMPACT)
	assert_eq(_showing(), [[CUT, false], [SHOCK, false], [IMPACT, true]])


func test_a_lethal_hit_still_shows() -> void:
	_hurt(1000)
	assert_eq(_showing(), [[CUT, true]])


# ── real sources ──────────────────────────────────────────────────────────────

func test_melee_is_a_light_cut() -> void:
	var enemy := Enemy.new()
	enemy.data = load("res://resources/enemies/melee_chaser.tres")
	autofree(enemy)
	enemy.melee_strike(_player, false)
	assert_eq(_showing(), [[CUT, false]])
	assert_eq(_health.current_health, 88)


func _bolt(damage: int, spell: SpellData) -> void:
	var bolt := Projectile.new()
	bolt._damage = damage
	bolt._spell = spell
	add_child(bolt)
	bolt._on_body_entered(_player)


func test_arrow_is_a_light_cut() -> void:
	_bolt(8, null)
	assert_eq(_showing(), [[CUT, false]])
	assert_eq(_health.current_health, 92)


func test_lightning_is_a_light_shock() -> void:
	var lightning: SpellData = load("res://resources/spells/lightning.tres")
	_bolt(lightning.damage, lightning)
	assert_eq(_showing(), [[SHOCK, false]])
	assert_eq(_health.current_health, 90)


func test_a_cone_passes_on_its_spells_kind() -> void:
	var spell := SpellData.new()
	spell.damage_kind = SHOCK
	var cone := ConeArea.new()
	cone._damage = 10
	cone._spell = spell
	autofree(cone)
	cone._damage_body(_player)
	assert_eq(_showing(), [[SHOCK, false]])


func test_only_lightning_is_a_shock() -> void:
	for spell: String in ["firebolt", "ice_cone"]:
		assert_eq((load("res://resources/spells/%s.tres" % spell) as SpellData).damage_kind, CUT)


func test_a_real_fall_is_an_impact() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(10, 1, 10)
	ground.add_child(shape)
	ground.position.y = -0.5
	add_child_autofree(ground)
	_player.position.y = 3.0
	_player.set_physics_process(true)
	await wait_physics_frames(60)
	assert_true(_player.is_on_floor())
	var lost: int = 100 - _health.current_health
	assert_between(lost, 1, 19)
	assert_eq(_showing(), [[IMPACT, false]])


func test_a_trap_is_a_heavy_cut_and_adds_no_bleeding() -> void:
	var trap := Trap.new()
	trap.data = load("res://resources/traps/floor_spikes.tres")
	add_child_autofree(trap)
	trap.set_physics_process(false)
	trap.trigger()
	trap.strike(_player)
	assert_eq(_showing(), [[CUT, true]])
	assert_eq(_health.current_health, 65)
	assert_null(Bleeding.of(_player))


func test_enemies_have_no_screen_effect() -> void:
	var enemy: Node = autofree((load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate())
	assert_eq(enemy.find_children("*", "CanvasLayer", true, false).size(), 0)


# ── on screen ─────────────────────────────────────────────────────────────────

func test_effects_sit_below_the_hud_and_ignore_the_mouse() -> void:
	assert_lt(_screen.layer, 1, "the HUD is on layer 1")
	_hurt(10)
	var rects: Array[Node] = _screen.find_children("*", "TextureRect", true, false)
	assert_gt(rects.size(), 0)
	for rect: TextureRect in rects:
		assert_eq(rect.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var visible_rects: Array = rects.filter(func(r: TextureRect) -> bool: return r.visible)
	assert_eq(visible_rects.size(), 1)
	_screen.advance(2.0)
	assert_eq(rects.filter(func(r: TextureRect) -> bool: return r.visible).size(), 0)


func test_art_keeps_crosshair_and_hud_clear_and_on_palette() -> void:
	var hud: Dictionary[String, Rect2i] = {
		"crosshair and play area": Rect2i(160, 80, 320, 160),
		"portrait and health": Rect2i(0, 280, 240, 80),
		"spell and level": Rect2i(490, 262, 150, 98),
		"spell icon": Rect2i(480, 8, 48, 48),
	}
	var palette: Dictionary[int, bool] = {}
	for line: String in FileAccess.get_file_as_string("res://assets/palettes/dawnbringer_32.gpl").split("\n"):
		var rgb: PackedStringArray = line.replace("\t", " ").split(" ", false)
		if rgb.size() >= 3 and rgb[0].is_valid_int():
			palette[Color8(int(rgb[0]), int(rgb[1]), int(rgb[2])).to_rgba32()] = true
	for kind: Health.DamageKind in [CUT, SHOCK, IMPACT]:
		for heavy: bool in [false, true]:
			var texture: Texture2D = ScreenDamage.texture_for(kind, heavy)
			assert_not_null(texture)
			if texture == null:
				continue
			var image: Image = texture.get_image()
			assert_eq(image.get_size(), Vector2i(640, 360))
			assert_false(image.is_invisible())
			for area: String in hud:
				assert_true(image.get_region(hud[area]).is_invisible(), "%d %s" % [kind, area])
			var strays: int = 0
			for y: int in 360:
				for x: int in 640:
					var pixel: Color = image.get_pixel(x, y)
					strays += int(pixel.a > 0.0 and not palette.has(pixel.to_rgba32()))
			assert_eq(strays, 0, "off-palette pixels, kind %d" % kind)
