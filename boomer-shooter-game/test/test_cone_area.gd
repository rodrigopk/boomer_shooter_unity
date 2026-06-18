extends GutTest

const ConeAreaScript = preload("res://scenes/spells/cone_area.gd")
const HealthScript = preload("res://scripts/components/health.gd")


# ── Pure geometry ───────────────────────────────────────────────────────────────

func test_in_cone_directly_ahead() -> void:
	var half := deg_to_rad(20.0)
	assert_true(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3(0, 0, -3), 6.0, half), "a point straight ahead within range is inside")


func test_in_cone_behind_is_outside() -> void:
	var half := deg_to_rad(20.0)
	assert_false(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3(0, 0, 3), 6.0, half), "a point directly behind is outside")


func test_in_cone_beyond_range_is_outside() -> void:
	var half := deg_to_rad(20.0)
	assert_false(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3(0, 0, -10), 6.0, half), "a point past the range is outside")


func test_in_cone_outside_angle_is_outside() -> void:
	var half := deg_to_rad(20.0)
	# 45° off-axis but within range — outside a 20° half-angle cone.
	assert_false(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3(3, 0, -3), 6.0, half), "a point wider than the half-angle is outside")


func test_in_cone_on_muzzle_is_inside() -> void:
	var half := deg_to_rad(20.0)
	assert_true(ConeAreaScript.in_cone(Vector3.ZERO, Vector3.FORWARD,
		Vector3.ZERO, 6.0, half), "a body on the muzzle counts as inside")


func test_bottom_radius() -> void:
	# range * tan(half_angle); tan(45°) = 1 → bottom radius == range.
	assert_almost_eq(ConeAreaScript.bottom_radius(5.0, deg_to_rad(45.0)), 5.0, 0.001,
		"bottom radius is range * tan(half_angle)")


# ── Integration: damage application ──────────────────────────────────────────────

func _body_with_health(layer: int) -> Node3D:
	# A minimal physics body on the given layer with a Health child (ADR-0018 resolver
	# looks for a child named "Health").
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE
	shape.shape = box
	body.add_child(shape)
	var health := HealthScript.new()
	health.name = "Health"
	health.max_health = 100
	body.add_child(health)
	return body


func test_apply_damage_tick_damages_body_inside_cone() -> void:
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10)
	autoqfree(cone)
	# Enemy layer is index 3 → collision_layer bit value 4; the player cone's mask (5)
	# detects it.
	var body := _body_with_health(4)
	add_child_autofree(body)
	body.global_position = Vector3(0, 0, -3)  # straight ahead, in range

	# Let the physics server register the overlap.
	await get_tree().physics_frame
	await get_tree().physics_frame

	cone.apply_damage_tick()
	var health: Health = Health.of(body)
	assert_eq(health.current_health, 90, "a body inside the cone takes one tick of damage")


func test_apply_damage_tick_ignores_body_outside_cone() -> void:
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10)
	autoqfree(cone)
	var body := _body_with_health(4)
	add_child_autofree(body)
	body.global_position = Vector3(0, 0, 3)  # directly behind the muzzle

	await get_tree().physics_frame
	await get_tree().physics_frame

	cone.apply_damage_tick()
	var health: Health = Health.of(body)
	assert_eq(health.current_health, 100, "a body behind the cone takes no damage")


func test_self_expiring_burst_frees_itself() -> void:
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10, Color.WHITE, 0.05)  # 0.05s lifetime burst
	assert_true(is_instance_valid(cone), "burst exists right after spawn")
	await get_tree().create_timer(0.15).timeout
	assert_false(is_instance_valid(cone), "burst frees itself after its lifetime")


func test_caller_owned_beam_persists() -> void:
	var cone: ConeArea = ConeAreaScript.spawn(Vector3.ZERO, Vector3.FORWARD,
		6.0, 40.0, 10)  # lifetime defaults to 0 → caller-owned
	autoqfree(cone)
	await get_tree().create_timer(0.15).timeout
	assert_true(is_instance_valid(cone), "a caller-owned beam is not auto-freed")
