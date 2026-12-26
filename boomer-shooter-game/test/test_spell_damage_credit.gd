extends GutTest

## Projectiles and cones announce the damage each spell deals (ADR-0034), so the
## spellbook can award experience without Health knowing about spells.

var _spell: SpellData
var _source: Node3D


func before_each() -> void:
	_spell = SpellData.new()
	_source = Node3D.new()
	add_child_autofree(_source)
	watch_signals(EventBus)


func _target(hp: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 4
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	var health := Health.new()
	health.name = "Health"
	health.max_health = hp
	body.add_child(health)
	add_child_autofree(body)
	body.global_position = Vector3(0, 0, -3)
	return body


func _projectile(damage: int, spell: SpellData) -> Projectile:
	var projectile := Projectile.new()
	projectile._source = _source
	projectile._damage = damage
	projectile._spell = spell
	add_child(projectile)
	return projectile


func _cone(damage: int) -> ConeArea:
	var cone: ConeArea = ConeArea.spawn(Vector3.ZERO, Vector3.FORWARD, 6.0, 40.0, damage,
		Color.WHITE, 0.0, ConeArea.PLAYER_LAYER, ConeArea.PLAYER_MASK, 0.5, _source,
		null, null, _spell)
	autoqfree(cone)
	return cone


func test_projectile_credits_a_normal_hit() -> void:
	_projectile(20, _spell)._on_body_entered(_target(50))
	assert_signal_emitted_with_parameters(EventBus, "spell_damage_dealt",
		[_spell, _source, 20, false])


func test_projectile_credits_a_lethal_hit_with_full_damage() -> void:
	_projectile(20, _spell)._on_body_entered(_target(5))
	assert_signal_emitted_with_parameters(EventBus, "spell_damage_dealt",
		[_spell, _source, 20, true])


func test_projectile_gives_no_credit_for_a_dead_target() -> void:
	var target := _target(5)
	Health.of(target).take_damage(5)
	_projectile(20, _spell)._on_body_entered(target)
	assert_signal_not_emitted(EventBus, "spell_damage_dealt")


func test_projectile_without_a_spell_gives_no_credit() -> void:
	_projectile(20, null)._on_body_entered(_target(50))
	assert_signal_not_emitted(EventBus, "spell_damage_dealt")


func test_cone_credits_each_tick_and_marks_the_kill() -> void:
	_target(15)
	var cone := _cone(10)
	await wait_physics_frames(2)
	cone.apply_damage_tick()
	assert_signal_emitted_with_parameters(EventBus, "spell_damage_dealt",
		[_spell, _source, 10, false])
	cone.apply_damage_tick()
	assert_signal_emitted_with_parameters(EventBus, "spell_damage_dealt",
		[_spell, _source, 10, true])
	cone.apply_damage_tick()
	assert_signal_emit_count(EventBus, "spell_damage_dealt", 2, "a dead target gives nothing")


# An archer can die while its arrow is still in the air.
func test_projectile_still_hits_after_its_shooter_is_freed() -> void:
	var target := _target(50)
	var projectile := _projectile(20, _spell)
	_source.free()
	projectile._on_body_entered(target)
	assert_eq(Health.of(target).current_health, 30)
	assert_signal_emitted_with_parameters(EventBus, "spell_damage_dealt",
		[_spell, null, 20, false])


func test_cone_still_hits_after_its_caster_is_freed() -> void:
	var target := _target(50)
	var cone := _cone(10)
	await wait_physics_frames(2)
	_source.free()
	cone.apply_damage_tick()
	assert_eq(Health.of(target).current_health, 40)
	assert_signal_emitted_with_parameters(EventBus, "spell_damage_dealt",
		[_spell, null, 10, false])
