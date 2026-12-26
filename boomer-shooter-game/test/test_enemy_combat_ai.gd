extends GutTest

## Tests for the combat-AI behaviour added by plans/enemy-combat-ai-and-telemetry.md:
##   - melee strike (range + cooldown) and the lunge attack (MeleeAttackState)
##   - strafe hand-off to the attack after the orbit time
##   - gated fleeing for casters (should_flee, flee cooldown, max flee time)
##   - casters side-stepping inside their distance band
## States are stepped by hand (state_machine.physics_update) with the target placed
## where the test needs it; no frames run, so positions only change when we set them.

const EnemyScene = preload("res://scenes/enemies/enemy.tscn")
const EnemyDataScript = preload("res://scripts/data/enemy_data.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")
const HealthScript = preload("res://scripts/components/health.gd")
const F = preload("res://scripts/factions.gd").Faction


class Actor:
	extends Node3D
	var faction: int = -1


func _melee_data() -> EnemyData:
	var d := EnemyDataScript.new()
	d.display_name = "Test Chaser"
	d.max_health = 50
	d.move_speed = 4.0
	d.damage = 12
	d.detection_range = 20.0
	d.faction = F.GOBLINOID
	d.strafe_distance = 3.5
	d.strafe_speed = 4.0
	d.orbit_time_min = 1.0
	d.orbit_time_max = 1.0
	d.attack_windup = 0.4
	d.lunge_speed = 9.0
	d.lunge_max_time = 0.6
	d.melee_range = 1.5
	d.attack_recover_time = 0.5
	d.melee_cooldown = 1.0
	return d


func _ranged_data() -> EnemyData:
	var d := EnemyDataScript.new()
	d.display_name = "Test Caster"
	d.max_health = 30
	d.move_speed = 2.0
	d.detection_range = 20.0
	d.faction = F.CULTIST
	d.spell = SpellDataScript.new()
	d.attack_range = 12.0
	d.preferred_distance = 8.0
	d.attack_cooldown = 2.0
	d.strafe_speed = 2.5
	d.orbit_flip_interval = 1.5
	d.flee_speed = 4.0
	d.flee_health_fraction = 0.4
	d.flee_hit_count = 2
	d.flee_hit_window = 1.5
	d.flee_cooldown = 6.0
	d.flee_max_time = 2.0
	return d


func _make_enemy(d: EnemyData) -> Enemy:
	var e := EnemyScene.instantiate() as Enemy
	e.data = d
	add_child_autofree(e)
	return e


func _make_actor(faction: int, hp: int = 100) -> Node3D:
	var a := Actor.new()
	a.faction = faction
	a.name = "Actor"
	var h := HealthScript.new()
	h.name = "Health"
	h.max_health = hp
	a.add_child(h)
	add_child_autofree(a)
	return a


func _step(e: Enemy, seconds: float, dt: float = 0.05) -> void:
	var t: float = 0.0
	while t < seconds - 0.0001:
		e._state_machine.physics_update(dt)
		e.tick_cooldowns(dt)
		t += dt


# ── should_flee (pure) ────────────────────────────────────────────────────────

func test_should_flee_ungated_always_flees() -> void:
	assert_true(Enemy.should_flee(1.0, 0.0, 1, 0, 100.0, 0.0), "no gating = legacy flee-on-every-hit")


func test_should_flee_on_low_health() -> void:
	assert_true(Enemy.should_flee(0.3, 0.4, 1, 2, 100.0, 6.0))
	assert_false(Enemy.should_flee(0.8, 0.4, 1, 2, 100.0, 6.0), "one hit at high HP: keep fighting")


func test_should_flee_on_burst_of_hits() -> void:
	assert_true(Enemy.should_flee(0.8, 0.4, 2, 2, 100.0, 6.0))


func test_should_flee_respects_cooldown() -> void:
	assert_false(Enemy.should_flee(0.1, 0.4, 3, 2, 2.0, 6.0), "fled 2s ago, cooldown 6s")


# ── caster reactions ──────────────────────────────────────────────────────────

func test_caster_keeps_fighting_after_a_single_hit() -> void:
	var e := _make_enemy(_ranged_data())
	var player := _make_actor(F.PLAYER)
	e.health().take_damage(5, player)
	assert_eq(e.current_state_name(), "reposition", "one chip hit engages instead of fleeing")


func test_caster_flees_after_a_burst_of_hits() -> void:
	var e := _make_enemy(_ranged_data())
	var player := _make_actor(F.PLAYER)
	e.health().take_damage(5, player)
	e.health().take_damage(5, player)
	assert_eq(e.current_state_name(), "flee")


func test_caster_flee_is_capped_by_max_time() -> void:
	var e := _make_enemy(_ranged_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -6)
	e.health().take_damage(20, player)  # 10/30 HP left → low health → flee
	assert_eq(e.current_state_name(), "flee")
	_step(e, 2.2)
	assert_eq(e.current_state_name(), "reposition", "flee ends after flee_max_time even in sight")


func test_caster_does_not_reflee_during_cooldown() -> void:
	var e := _make_enemy(_ranged_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -6)
	e.health().take_damage(20, player)
	_step(e, 2.2)
	e.health().take_damage(1, player)
	assert_eq(e.current_state_name(), "reposition", "flee cooldown keeps it fighting")


func test_caster_sidesteps_inside_its_band() -> void:
	var e := _make_enemy(_ranged_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -8)  # exactly preferred distance
	e.acquire_target(player)
	e._state_machine.transition_to("reposition")
	_step(e, 0.1)
	var v := Vector3(e.velocity.x, 0, e.velocity.z)
	assert_gt(v.length(), 0.1, "moves instead of standing still")
	assert_almost_eq(v.normalized().dot(Vector3(0, 0, -1)), 0.0, 0.2, "mostly sideways to the player")


# ── melee strike ──────────────────────────────────────────────────────────────

func test_melee_strike_in_range_damages_and_starts_cooldown() -> void:
	var e := _make_enemy(_melee_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -1.0)
	watch_signals(EventBus)
	assert_true(e.melee_strike(player))
	assert_eq(Health.of(player).current_health, 88)
	assert_signal_emitted(EventBus, "enemy_attacked")
	assert_false(e.melee_strike(player), "cooldown blocks an immediate second strike")


func test_melee_strike_out_of_range_misses() -> void:
	var e := _make_enemy(_melee_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -3.0)
	assert_false(e.melee_strike(player))
	assert_eq(Health.of(player).current_health, 100)


func test_melee_impact_plays_when_a_strike_damages_an_enemy() -> void:
	var chaser := _make_enemy(_melee_data())
	var target := _make_enemy(_ranged_data())
	var impact: AudioStreamPlayer = AudioManager._melee_impact_player
	impact.stop()
	target.global_position = Vector3(0, 0, -3.0)
	assert_false(chaser.melee_strike(target))
	assert_false(impact.playing, "a missed strike has no impact sound")
	target.global_position = Vector3(0, 0, -1.0)
	assert_true(chaser.melee_strike(target))
	assert_eq(Health.of(target).current_health, 18)
	assert_true(impact.playing, "a strike that damages an enemy plays the impact")


# ── strafe → attack → lunge ───────────────────────────────────────────────────

func test_strafe_hands_off_to_attack_after_orbit_time() -> void:
	var e := _make_enemy(_melee_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -3.5)
	e.acquire_target(player)
	e._state_machine.transition_to("strafe")
	_step(e, 0.5)
	assert_eq(e.current_state_name(), "strafe")
	_step(e, 0.6)
	assert_eq(e.current_state_name(), "attack")


func test_attack_winds_up_then_lunges_then_strikes() -> void:
	var e := _make_enemy(_melee_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -3.0)
	e.acquire_target(player)
	e._state_machine.transition_to("attack")
	_step(e, 0.2)
	assert_almost_eq(Vector2(e.velocity.x, e.velocity.z).length(), 0.0, 0.01, "holds still while winding up")
	_step(e, 0.3)
	assert_almost_eq(e.velocity.z, -9.0, 0.1, "lunges at the target at lunge_speed")
	# Simulate the lunge closing the gap, then the strike lands.
	e.global_position = Vector3(0, 0, -2.0)
	_step(e, 0.05)
	assert_eq(Health.of(player).current_health, 88, "strike lands once in melee range")
	_step(e, 0.6)
	assert_eq(e.current_state_name(), "strafe", "recovers back to orbiting")


func test_orc_slash_plays_through_recovery_and_resets_when_interrupted() -> void:
	var d: EnemyData = load("res://resources/enemies/melee_chaser.tres").duplicate()
	d.patrol_axis_max_length = 0.0
	var e := _make_enemy(d)
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -1.0)
	var sprite: Sprite3D = e.get_node("Sprite3D")
	var frames: SpriteFrames = d.melee_attack_frames
	e.acquire_target(player)
	e._state_machine.transition_to("attack")
	assert_eq(sprite.texture, frames.get_frame_texture(&"windup", 0), "wind-up starts on entry")
	_step(e, d.attack_windup, d.attack_windup)
	e._update_walk(d.lunge_speed, 0.1)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 1), "lunge starts the swing")
	_step(e, 0.02, 0.02)
	assert_eq(Health.of(player).current_health, 88, "close targets still take damage immediately")
	_step(e, 0.10)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 3), "follow-through plays during recovery")
	_step(e, 0.15)
	assert_eq(sprite.texture, d.sprite_texture, "the swing ends before recovery finishes")
	e._state_machine.transition_to("idle")
	e.acquire_target(player)
	e._state_machine.transition_to("attack")
	_step(e, d.attack_windup, d.attack_windup)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 1), "the next attack restarts the swing")
	e._state_machine.transition_to("idle")
	assert_eq(sprite.texture, d.sprite_texture, "leaving the attack clears the swing")


func test_attack_whiffs_if_target_dodges() -> void:
	var e := _make_enemy(_melee_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -6.0)
	watch_signals(EventBus)
	e.acquire_target(player)
	e._state_machine.transition_to("attack")
	assert_signal_not_emitted(EventBus, "enemy_melee_swung", "wind-up has no swing yet")
	_step(e, 0.4 + 0.65)  # windup + whole lunge, never reaching the target
	assert_signal_emit_count(EventBus, "enemy_melee_swung", 1, "a missed lunge still swings once")
	assert_eq(Health.of(player).current_health, 100, "dodged lunge deals no damage")
	_step(e, 0.6)
	assert_ne(e.current_state_name(), "attack", "recovers and goes back to closing in")


func test_contact_damage_repeats_on_cooldown() -> void:
	var e := _make_enemy(_melee_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -0.5)
	e.acquire_target(player)
	assert_true(e.melee_strike(player))
	e.tick_cooldowns(1.05)
	assert_true(e.melee_strike(player), "still in contact after the cooldown: hits again")
	assert_eq(Health.of(player).current_health, 76)


# ── caster target leading (pure) ──────────────────────────────────────────────

func test_aim_point_without_lead_is_target() -> void:
	var p: Vector3 = Enemy.aim_point(Vector3(0, 1, -10), Vector3(5, 0, 0), Vector3.ZERO, 10.0, 0.0)
	assert_almost_eq(p.x, 0.0, 0.001)


func test_aim_point_full_lead_predicts_flight_time() -> void:
	# 10 m at 10 m/s = 1 s flight; target strafing +X at 5 m/s → aim 5 m ahead.
	var p: Vector3 = Enemy.aim_point(Vector3(0, 0, -10), Vector3(5, 0, 0), Vector3.ZERO, 10.0, 1.0)
	assert_almost_eq(p.x, 5.0, 0.001)


func test_aim_point_partial_lead_scales() -> void:
	var p: Vector3 = Enemy.aim_point(Vector3(0, 0, -10), Vector3(5, 0, 0), Vector3.ZERO, 10.0, 0.5)
	assert_almost_eq(p.x, 2.5, 0.001)


func test_aim_point_ignores_vertical_velocity() -> void:
	var p: Vector3 = Enemy.aim_point(Vector3(0, 0, -10), Vector3(0, -9, 0), Vector3.ZERO, 10.0, 1.0)
	assert_almost_eq(p.y, 0.0, 0.001, "don't lead into the floor when the target is falling/jumping")


# ── body_center ───────────────────────────────────────────────────────────────

func test_body_center_uses_collision_shape_offset() -> void:
	var a := _make_actor(F.PLAYER)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.position = Vector3(0, 0.9, 0)
	a.add_child(shape)
	a.global_position = Vector3(2, 0, 3)
	assert_eq(Enemy.body_center(a), Vector3(2, 0.9, 3), "aim at the chest, not the feet")


func test_body_center_falls_back_to_origin() -> void:
	var a := _make_actor(F.PLAYER)
	a.global_position = Vector3(1, 2, 3)
	assert_eq(Enemy.body_center(a), Vector3(1, 2, 3))


# ── attack slots ──────────────────────────────────────────────────────────────

func test_attack_slot_free_when_nobody_attacking() -> void:
	var d := _melee_data()
	d.max_simultaneous_attackers = 1
	var e := _make_enemy(d)
	var player := _make_actor(F.PLAYER)
	assert_true(e.attack_slot_free(player))


func test_attack_slot_taken_by_ally_attacking_same_target() -> void:
	var d := _melee_data()
	d.max_simultaneous_attackers = 1
	var a := _make_enemy(d)
	var b := _make_enemy(d)
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -6)
	a.acquire_target(player)
	a._state_machine.transition_to("attack")
	assert_false(b.attack_slot_free(player), "one attacker at a time")
	var other := _make_actor(F.PLAYER)
	assert_true(b.attack_slot_free(other), "slots are per target")


func test_attack_slots_unlimited_by_default() -> void:
	var d := _melee_data()
	var a := _make_enemy(d)
	var b := _make_enemy(d)
	var player := _make_actor(F.PLAYER)
	a.acquire_target(player)
	a._state_machine.transition_to("attack")
	assert_true(b.attack_slot_free(player))


func test_strafe_waits_for_a_free_slot() -> void:
	var d := _melee_data()
	d.max_simultaneous_attackers = 1
	var a := _make_enemy(d)
	var b := _make_enemy(d)
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -3.5)
	a.acquire_target(player)
	a._state_machine.transition_to("attack")
	b.acquire_target(player)
	b._state_machine.transition_to("strafe")
	_step(b, 1.5)
	assert_eq(b.current_state_name(), "strafe", "keeps circling while the slot is taken")


func test_lunge_direction_locks_at_start_so_sidesteps_dodge() -> void:
	var e := _make_enemy(_melee_data())
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0, 0, -3.0)
	e.acquire_target(player)
	e._state_machine.transition_to("attack")
	_step(e, 0.45)  # wind-up done, lunge started towards (0, 0, -3)
	player.global_position = Vector3(3.0, 0, -3.0)  # player side-steps
	_step(e, 0.05)
	assert_almost_eq(e.velocity.x, 0.0, 0.01, "the lunge does not home in on the new position")
	assert_almost_eq(e.velocity.z, -9.0, 0.1)


func test_orc_animates_during_charge_windup_and_resets_when_interrupted() -> void:
	var data: EnemyData = load("res://resources/enemies/melee_chaser.tres").duplicate()
	data.patrol_axis_max_length = 0.0
	var orc := _make_enemy(data)
	var player := _make_actor(F.PLAYER)
	player.global_position = Vector3(0.0, 0.0, -4.0)
	orc.acquire_target(player)
	var sprite := orc.get_node("Sprite3D") as Sprite3D
	var frames := data.melee_attack_frames

	orc._state_machine.transition_to("attack")
	assert_eq(sprite.texture, frames.get_frame_texture(&"windup", 0))
	assert_eq(sprite.modulate, Color.WHITE)
	_step(orc, 0.15)
	assert_eq(sprite.texture, frames.get_frame_texture(&"windup", 1))
	_step(orc, 0.15)
	assert_eq(sprite.texture, frames.get_frame_texture(&"windup", 2))
	orc.health().take_damage(1, player)
	assert_eq(sprite.modulate, Enemy.HIT_TINT)
	orc.tick_cooldowns(Enemy.HIT_FLASH_TIME + 0.01)
	assert_eq(sprite.modulate, Color.WHITE)
	orc._state_machine.transition_to("idle")
	assert_eq(sprite.texture, data.sprite_texture)

	orc.acquire_target(player)
	orc._state_machine.transition_to("attack")
	_step(orc, 0.49, 0.49)
	assert_eq(sprite.texture, frames.get_frame_texture(&"windup", 2))
	assert_eq(orc.velocity, Vector3.ZERO)
	_step(orc, 0.02, 0.02)
	assert_eq(sprite.texture, frames.get_frame_texture(&"attack", 1))


# ── tint feedback: yellow wind-up, red hit flash ──────────────────────────────

func test_tint_priority() -> void:
	assert_eq(Enemy.tint_for(0.0, false), Color.WHITE)
	assert_eq(Enemy.tint_for(0.0, true), Enemy.TELEGRAPH_TINT)
	assert_eq(Enemy.tint_for(0.1, false), Enemy.HIT_TINT)
	assert_eq(Enemy.tint_for(0.1, true), Enemy.HIT_TINT, "a hit flash shows even mid wind-up")


func test_wind_up_tint_is_yellow_and_hit_tint_is_red() -> void:
	assert_gt(Enemy.TELEGRAPH_TINT.g, 0.7, "yellow: strong green")
	assert_lt(Enemy.TELEGRAPH_TINT.b, 0.5, "yellow: little blue")
	assert_lt(Enemy.HIT_TINT.g, 0.5, "red: little green")


func test_hit_flashes_red_then_clears() -> void:
	for d in [_melee_data(), _ranged_data()]:
		var e := _make_enemy(d)
		var player := _make_actor(F.PLAYER)
		e.health().take_damage(1, player)
		assert_eq(e.get_node("Sprite3D").modulate, Enemy.HIT_TINT, "%s flashes red when hit" % d.display_name)
		e.tick_cooldowns(Enemy.HIT_FLASH_TIME + 0.01)
		assert_eq(e.get_node("Sprite3D").modulate, Color.WHITE, "%s returns to normal" % d.display_name)


func test_hit_during_wind_up_returns_to_yellow() -> void:
	var e := _make_enemy(_melee_data())
	e.set_telegraph(true)
	assert_eq(e.get_node("Sprite3D").modulate, Enemy.TELEGRAPH_TINT)
	e.health().take_damage(1, null)
	assert_eq(e.get_node("Sprite3D").modulate, Enemy.HIT_TINT)
	e.tick_cooldowns(Enemy.HIT_FLASH_TIME + 0.01)
	assert_eq(e.get_node("Sprite3D").modulate, Enemy.TELEGRAPH_TINT, "still winding up after the flash")
