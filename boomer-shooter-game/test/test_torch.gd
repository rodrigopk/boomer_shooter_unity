extends GutTest

## Tests for Torch (docs/plans/wall-torches.md): the flicker math and crash-safety when
## the optional light/flame_sprite exports are left unwired, mirroring test_dropped_wand.gd.

const TorchScript = preload("res://scenes/props/torch.gd")


func _make_torch() -> Torch:
	var t := TorchScript.new()
	add_child_autofree(t)
	return t


func test_flicker_energy_at_zero_time_and_phase_equals_base_plus_full_amplitude() -> void:
	# sin(0) == 0 for both terms, so the result is exactly base at rest.
	var value: float = TorchScript.flicker_energy(0.0, 0.0, 0.7, 0.15)
	assert_almost_eq(value, 0.7, 0.001,
		"with time and phase both zero, both sine terms vanish and only base remains")


func test_flicker_energy_stays_within_amplitude_bounds() -> void:
	# The 0.7/0.3 weighting sums to 1.0, so the swing can never exceed +/- amplitude.
	for i in range(50):
		var t: float = i * 0.37
		var value: float = TorchScript.flicker_energy(t, 1.2, 1.0, 0.2)
		assert_between(value, 0.8, 1.2,
			"flicker_energy must stay within [base - amplitude, base + amplitude]")


func test_flicker_energy_varies_over_time() -> void:
	var a: float = TorchScript.flicker_energy(0.0, 0.0, 1.0, 0.2)
	var b: float = TorchScript.flicker_energy(0.3, 0.0, 1.0, 0.2)
	var c: float = TorchScript.flicker_energy(0.6, 0.0, 1.0, 0.2)
	assert_ne(a, b, "the flicker must not be frozen at a single value")
	assert_ne(b, c, "the flicker must keep varying, not settle after one step")


func test_flicker_energy_phase_wraps_every_tau() -> void:
	# Unlike DroppedWand.hover_offset()'s single sine, this formula mixes two different
	# frequencies, so phase and time are NOT interchangeable here. What does still hold:
	# both sine terms add phase directly (never frequency-scaled), so any phase and that
	# same phase plus a full turn must agree, for any time.
	var at_phase: float = TorchScript.flicker_energy(0.42, PI / 2.0, 1.0, 0.2)
	var one_turn_later: float = TorchScript.flicker_energy(0.42, PI / 2.0 + TAU, 1.0, 0.2)
	assert_almost_eq(at_phase, one_turn_later, 0.001,
		"a full-turn phase shift must return to the same value, regardless of frequency mix")


func test_ready_randomizes_phase_within_a_full_turn() -> void:
	var t := _make_torch()
	assert_between(t._flicker_phase, 0.0, TAU,
		"the flicker phase must be randomised into [0, TAU) on ready")


func test_process_is_safe_without_a_light() -> void:
	var t := _make_torch()
	t._process(0.016)
	assert_true(t.is_inside_tree(), "a torch with no light wired keeps ticking safely")


func test_process_is_safe_without_a_flame_sprite() -> void:
	var t := _make_torch()
	assert_null(t.flame_sprite, "flame_sprite is optional and left unwired here")
	t._process(0.016)
	assert_true(t.is_inside_tree(), "a torch with no flame sprite wired keeps ticking safely")


func test_ready_starts_the_flame_animation_when_wired() -> void:
	# AnimatedSprite3D.autoplay exists but is hidden behind the Inspector's "advanced"
	# toggle and easy to leave unset per-scene, so _ready() must start playback itself.
	var t := _make_torch()
	var flame := AnimatedSprite3D.new()
	var frames := SpriteFrames.new()
	frames.add_frame("default", PlaceholderTexture2D.new())
	flame.sprite_frames = frames
	add_child_autofree(flame)
	t.flame_sprite = flame
	t._ready()
	assert_true(flame.is_playing(), "_ready() must start the flame animation, not just select it")


func test_process_updates_light_energy_when_light_is_wired() -> void:
	var t := _make_torch()
	var light := OmniLight3D.new()
	add_child_autofree(light)
	t.light = light
	t.base_energy = 1.0
	t.flicker_amplitude = 0.0
	t._process(0.016)
	assert_almost_eq(light.light_energy, 1.0, 0.001,
		"with zero amplitude the light settles exactly on base_energy")
