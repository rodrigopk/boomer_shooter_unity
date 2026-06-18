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
