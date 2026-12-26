extends GutTest

## Tests for the bot playtester's pure aiming / steering maths (ADR-0030).

const EPS := 0.001


func test_yaw_facing_minus_z_is_zero() -> void:
	assert_almost_eq(BotPilot.yaw_to(Vector3.ZERO, Vector3(0, 0, -5)), 0.0, EPS)


func test_yaw_facing_plus_x_is_minus_half_pi() -> void:
	# Godot cameras look down -Z; turning right (towards +X) is a negative yaw.
	assert_almost_eq(BotPilot.yaw_to(Vector3.ZERO, Vector3(5, 0, 0)), -PI / 2.0, EPS)


func test_pitch_up_to_higher_target() -> void:
	assert_almost_eq(BotPilot.pitch_to(Vector3.ZERO, Vector3(0, 1, -1)), PI / 4.0, EPS)


func test_step_angle_limits_turn() -> void:
	assert_almost_eq(BotPilot.step_angle(0.0, 1.0, 0.25), 0.25, EPS)
	assert_almost_eq(BotPilot.step_angle(0.0, -1.0, 0.25), -0.25, EPS)
	assert_almost_eq(BotPilot.step_angle(0.0, 0.1, 0.25), 0.1, EPS, "reaches target when close")


func test_step_angle_takes_short_way_round() -> void:
	# From 170° to -170° is a 20° turn through 180°, not 340° the long way.
	var out: float = BotPilot.step_angle(deg_to_rad(170.0), deg_to_rad(-170.0), deg_to_rad(5.0))
	assert_almost_eq(rad_to_deg(out), 175.0, 0.01)


func test_lead_position_static_target_is_unchanged() -> void:
	var p: Vector3 = BotPilot.lead_position(Vector3(0, 0, -10), Vector3.ZERO, Vector3.ZERO, 14.0)
	assert_almost_eq(p.distance_to(Vector3(0, 0, -10)), 0.0, EPS)


func test_lead_position_leads_moving_target() -> void:
	# 10 m away at 10 m/s projectile = 1 s flight; target moving +X at 3 m/s.
	var p: Vector3 = BotPilot.lead_position(Vector3(0, 0, -10), Vector3(3, 0, 0), Vector3.ZERO, 10.0)
	assert_almost_eq(p.x, 3.0, EPS)


func test_world_to_local_move_forward() -> void:
	# Facing -Z (yaw 0), moving towards -Z is "forward" = input y -1.
	var v: Vector2 = BotPilot.world_to_input(Vector3(0, 0, -1), 0.0)
	assert_almost_eq(v.x, 0.0, EPS)
	assert_almost_eq(v.y, -1.0, EPS)


func test_world_to_local_move_right_when_turned() -> void:
	# Facing +X (yaw -PI/2): moving +Z is to the bot's right = input x +1.
	var v: Vector2 = BotPilot.world_to_input(Vector3(0, 0, 1), -PI / 2.0)
	assert_almost_eq(v.x, 1.0, EPS)
	assert_almost_eq(v.y, 0.0, EPS)


func test_in_fov() -> void:
	assert_true(BotPilot.in_fov(Vector3.ZERO, 0.0, Vector3(1, 0, -5), 90.0))
	assert_false(BotPilot.in_fov(Vector3.ZERO, 0.0, Vector3(0, 0, 5), 90.0), "behind")
	assert_false(BotPilot.in_fov(Vector3.ZERO, 0.0, Vector3(5, 0, -1), 90.0), "outside 45° half-angle")


# ── bot match runner arg parsing ─────────────────────────────────────────────

const BotMatchScript = preload("res://scripts/debug/bot_match.gd")


func test_parse_args_key_values_and_flags() -> void:
	var out: Dictionary = BotMatchScript.parse_args(PackedStringArray(
		["--bot", "--scene=res://scenes/levels/debug/torch_keep.tscn", "--seed=7", "positional"]))
	assert_eq(out["bot"], "true")
	assert_eq(out["scene"], "res://scenes/levels/debug/torch_keep.tscn")
	assert_eq(out["seed"], "7")
	assert_false(out.has("positional"))


# ── interact points wait for their own switch ─────────────────────────────────

func test_nearest_switch_picks_closest_within_radius() -> void:
	var a := ObjectiveSwitch.new()
	var b := ObjectiveSwitch.new()
	add_child_autofree(a)
	add_child_autofree(b)
	a.global_position = Vector3(-3.7, 1.35, -3.3)
	b.global_position = Vector3(3.7, 1.35, -17.3)
	var switches: Array[Node] = [a, b]
	assert_eq(BotPilot.nearest_switch(switches, Vector3(-3.7, 0, -3.0), 2.5), a)
	assert_eq(BotPilot.nearest_switch(switches, Vector3(3.7, 0, -17.0), 2.5), b)
	assert_null(BotPilot.nearest_switch(switches, Vector3(0, 0, 6), 2.5), "none nearby")


func test_shallow_drop_is_safe_to_step_down() -> void:
	assert_true(BotPilot.is_safe_drop(0.5), "ramp steps and small ledges are walkable")


func test_drop_deeper_than_a_jump_is_a_ledge() -> void:
	# A 1.5 m pool or balcony edge can't be climbed back out of (jump height ~1 m), so
	# the bot treats it as a ledge instead of stepping off mid-fight.
	assert_false(BotPilot.is_safe_drop(1.5))


# Rejoining the route after a fight dragged the bot away from it (e.g. into a side room).

func test_rejoin_keeps_a_visible_waypoint() -> void:
	var visible := func(_i: int) -> bool: return true
	assert_eq(BotPilot.rejoin_index(3, 10, PackedInt32Array(), visible), 3)


func test_rejoin_skips_to_first_visible_later_waypoint() -> void:
	var visible := func(i: int) -> bool: return i >= 6
	assert_eq(BotPilot.rejoin_index(3, 10, PackedInt32Array(), visible), 6)


func test_rejoin_never_skips_an_interact_point() -> void:
	var visible := func(i: int) -> bool: return i >= 6
	assert_eq(BotPilot.rejoin_index(3, 10, PackedInt32Array([5]), visible), 3,
		"the lever at 5 must still be pulled")


func test_rejoin_never_leaves_a_hidden_interact_point() -> void:
	var visible := func(i: int) -> bool: return i >= 4
	assert_eq(BotPilot.rejoin_index(3, 10, PackedInt32Array([3]), visible), 3)


func test_rejoin_looks_only_a_few_waypoints_ahead() -> void:
	var visible := func(i: int) -> bool: return i == 9
	assert_eq(BotPilot.rejoin_index(1, 12, PackedInt32Array(), visible), 1)


func test_spell_slot_maps_names_and_defaults_to_fire() -> void:
	assert_eq(BotPilot.spell_slot("fire"), 0)
	assert_eq(BotPilot.spell_slot("ice"), 1)
	assert_eq(BotPilot.spell_slot("lightning"), 2)
	assert_eq(BotPilot.spell_slot(""), 0)


# ── traps ─────────────────────────────────────────────────────────────────────

func test_stepping_into_a_trap_zone_is_refused() -> void:
	var half := Vector2(0.9, 0.9)
	assert_true(BotPilot.steps_into(Vector3(1.4, 0, 0), Vector3(0.8, 0, 0), half))
	assert_false(BotPilot.steps_into(Vector3(1.4, 0, 0), Vector3(1.0, 0, 0), half), "beside it")
	assert_false(BotPilot.steps_into(Vector3(1.4, 4, 0), Vector3(0.8, 4, 0), half), "a floor above")


func test_a_bot_already_in_a_trap_zone_may_walk_out() -> void:
	assert_false(BotPilot.steps_into(Vector3(0.5, 0, 0), Vector3(0.8, 0, 0), Vector2(0.9, 0.9)))


func test_trap_zones_cover_raised_plates_and_running_traps_only() -> void:
	var level: Node3D = add_child_autofree(Node3D.new())
	var spikes: Trap = preload("res://scenes/traps/spike_trap.tscn").instantiate()
	var plate: PressurePlate = preload("res://scenes/traps/pressure_plate.tscn").instantiate()
	plate.traps = [spikes]
	level.add_child(spikes)
	level.add_child(plate)
	assert_ne(BotPilot.trap_zone(plate), Vector2.ZERO)
	assert_eq(BotPilot.trap_zone(spikes), Vector2.ZERO, "sunk spikes are safe to cross")
	spikes.trigger()
	assert_eq(BotPilot.trap_zone(plate), Vector2.ZERO, "a sunk plate does nothing")
	assert_ne(BotPilot.trap_zone(spikes), Vector2.ZERO)
