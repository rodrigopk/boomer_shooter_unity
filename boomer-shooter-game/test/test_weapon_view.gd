extends GutTest

## Tests for the wand viewmodel (ADR-0022). We assert state — the tracked spell
## color and the pure bob-offset math — not drawn pixels or layout, which are
## volatile and not worth a fragile test (CLAUDE.md → Testing).

const WeaponViewScript = preload("res://scenes/ui/weapon_view.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")


func _make_view() -> Control:
	var view: Control = WeaponViewScript.new()
	add_child_autofree(view)
	return view


# ── Per-spell recolor (mirrors the crosshair) ─────────────────────────────────

func test_color_defaults_to_white() -> void:
	var view := _make_view()
	assert_eq(view.current_color(), Color.WHITE, "wand glow should start white")


func test_active_spell_changed_updates_color() -> void:
	var view := _make_view()
	var spell := SpellDataScript.new()
	spell.color = Color.RED
	EventBus.active_spell_changed.emit(spell)
	assert_eq(view.current_color(), Color.RED, "wand should adopt the active spell's color")


func test_null_spell_keeps_previous_color() -> void:
	var view := _make_view()
	var spell := SpellDataScript.new()
	spell.color = Color.BLUE
	EventBus.active_spell_changed.emit(spell)
	EventBus.active_spell_changed.emit(null)
	assert_eq(view.current_color(), Color.BLUE, "a null spell should be ignored, keeping the last color")


# ── Walk-bob math (pure, node-free) ───────────────────────────────────────────

func test_bob_offset_is_zero_when_standing_still() -> void:
	assert_eq(WeaponViewScript.bob_offset(1.23, 0.0, 5.0), Vector2.ZERO, "no speed => no bob")


func test_bob_offset_vertical_bounce_at_time_zero() -> void:
	# At t=0: x = sin(0)*amp*speed = 0; y = |cos(0)|*amp*0.5*speed = 2.5
	var off: Vector2 = WeaponViewScript.bob_offset(0.0, 1.0, 5.0)
	assert_almost_eq(off.x, 0.0, 0.001, "x sway is zero at t=0")
	assert_almost_eq(off.y, 2.5, 0.001, "y bounce is half-amplitude at t=0")


func test_bob_offset_horizontal_peak() -> void:
	# At t=PI/2: x = sin(PI/2)*amp*speed = full amplitude
	var off: Vector2 = WeaponViewScript.bob_offset(PI / 2.0, 1.0, 5.0)
	assert_almost_eq(off.x, 5.0, 0.001, "x sway peaks at full amplitude")


func test_bob_offset_scales_with_speed() -> void:
	var half: Vector2 = WeaponViewScript.bob_offset(PI / 2.0, 0.5, 5.0)
	assert_almost_eq(half.x, 2.5, 0.001, "bob amplitude scales linearly with normalized speed")


# ── Pixel snapping (pure, node-free) ──────────────────────────────────────────
# A sprite drawn at fractional coordinates resamples — rows of pixels duplicate and drop
# as it bobs, so the wand appears to warp. Snapping is what keeps it crisp.

func test_snapped_position_rounds_to_whole_pixels() -> void:
	var p: Vector2 = WeaponViewScript.snapped_position(Vector2(100.0, 200.0), Vector2(1.4, -2.6))
	assert_eq(p, Vector2(101.0, 197.0), "bob offsets should land the wand on whole pixels")


func test_snapped_position_rounds_halves_away_from_zero() -> void:
	# Symmetric about the rest position, so the wand doesn't drift one way over time.
	var p: Vector2 = WeaponViewScript.snapped_position(Vector2.ZERO, Vector2(2.5, -2.5))
	assert_eq(p, Vector2(3.0, -3.0), "halves round away from zero in both directions")


# ── Tip anchoring ─────────────────────────────────────────────────────────────
# The muzzle flash and fizzle smoke are still procedural, so they need to know where the
# wand's burnt tip is.

func test_tip_position_tracks_sprite_and_tip_offsets() -> void:
	var view := _make_view()
	view.size = Vector2(640.0, 360.0)
	view.sprite_offset = Vector2(4.0, -96.0)
	view.tip_offset = Vector2(28.0, 10.0)
	# Bottom-centre (320, 360) + sprite_offset = canvas origin (324, 264); + tip_offset.
	assert_eq(view.tip_position(), Vector2(352.0, 274.0), "tip = bottom-centre + sprite_offset + tip_offset")


func test_tip_position_is_integral_for_integral_offsets() -> void:
	var view := _make_view()
	view.size = Vector2(640.0, 360.0)
	var tip: Vector2 = view.tip_position()
	assert_eq(tip, tip.round(), "an integral tip keeps the flash bloom from shimmering against the snapped sprite")


# ── Fizzle & switch feedback (ADR-0023) ───────────────────────────────────────

func test_spell_fizzled_keeps_color() -> void:
	var view := _make_view()
	var spell := SpellDataScript.new()
	spell.color = Color.RED
	EventBus.active_spell_changed.emit(spell)
	EventBus.spell_fizzled.emit()
	assert_eq(view.current_color(), Color.RED, "a fizzle is feedback only — color is unchanged")


func test_held_wand_changed_kicks_off_switch_drop() -> void:
	var view := _make_view()
	# held_wand_changed should immediately offset the wand downward (it then tweens back).
	EventBus.held_wand_changed.emit(null)
	assert_gt(view._switch_offset, 0.0, "drawing/picking a wand drops it before it rises back")
