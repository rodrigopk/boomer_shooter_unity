extends GutTest

const ObjectiveSwitchScript = preload("res://scripts/objective_switch.gd")


func test_switch_is_not_activated_initially() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	assert_false(sw.is_activated(), "switch should not be activated initially")


func test_activate_sets_activated() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	sw.activate()
	assert_true(sw.is_activated(), "switch should be activated after activate()")


func test_activate_is_idempotent() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	watch_signals(EventBus)
	sw.activate()
	sw.activate()
	assert_signal_emit_count(EventBus, "chain_pulled", 1)
	assert_true(sw.is_activated(), "double-activate should leave switch activated")


func test_activate_emits_objective_activated_signal() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	watch_signals(EventBus)
	sw.activate()
	assert_signal_emitted(EventBus, "objective_activated")


func test_second_activate_does_not_emit_again() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	sw.activate()
	watch_signals(EventBus)
	sw.activate()
	assert_signal_not_emitted(EventBus, "objective_activated",
		"second activate should not re-emit signal")


func test_interact_toggles_and_waits_for_each_animation() -> void:
	var sw := ObjectiveSwitchScript.new()
	var sprite := AnimatedSprite3D.new()
	sprite.sprite_frames = preload("res://assets/textures/props/gargoyle_chain.res")
	sw.add_child(sprite)
	sw.chain_sprite = sprite
	add_child_autofree(sw)
	var player := Node3D.new()
	player.add_to_group("player")
	add_child_autofree(player)
	sw._on_body_entered(player)
	var interaction := InputEventAction.new()
	interaction.action = &"interact"
	interaction.pressed = true
	watch_signals(EventBus)

	sw._unhandled_input(interaction)
	assert_true(sw.is_activated())
	assert_eq(sprite.animation, &"pull_down")
	sw._unhandled_input(interaction)
	assert_true(sw.is_activated())
	assert_signal_not_emitted(EventBus, "objective_deactivated")

	sprite.stop()
	sw._unhandled_input(interaction)
	assert_false(sw.is_activated())
	assert_eq(sprite.animation, &"retract")
	assert_signal_emitted(EventBus, "objective_deactivated")
	sw._unhandled_input(interaction)
	assert_false(sw.is_activated())

	sprite.stop()
	sw._unhandled_input(interaction)
	assert_true(sw.is_activated())
	assert_eq(sprite.animation, &"pull_down")


func test_deactivate_is_idempotent() -> void:
	var sw := ObjectiveSwitchScript.new()
	add_child_autofree(sw)
	sw.activate()
	watch_signals(EventBus)
	sw.deactivate()
	sw.deactivate()
	assert_false(sw.is_activated())
	assert_signal_emit_count(EventBus, "objective_deactivated", 1)
	assert_signal_not_emitted(EventBus, "chain_pulled")


func test_gargoyle_animation_frames_contain_visible_pixels() -> void:
	var frames: SpriteFrames = preload("res://assets/textures/props/gargoyle_chain.res")
	var first_frame := frames.get_frame_texture(&"pull_down", 0) as AtlasTexture
	var atlas_image := first_frame.atlas.get_image()
	assert_not_null(atlas_image, "the saved gargoyle atlas must contain image data")
	if atlas_image == null:
		return
	for animation: StringName in [&"pull_down", &"retract"]:
		for index: int in frames.get_frame_count(animation):
			var frame := frames.get_frame_texture(animation, index) as AtlasTexture
			var image := atlas_image.get_region(Rect2i(frame.region))
			assert_true(image.get_used_rect().has_area(),
				"%s frame %d must contain visible pixels" % [animation, index])
