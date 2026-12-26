extends GutTest

## Tests for the shared trap life cycle and damage (ADR-0035).

var _trap: Trap


func before_each() -> void:
	_trap = Trap.new()
	_trap.data = _make_data()
	add_child_autofree(_trap)
	# Tests step time by hand.
	_trap.set_physics_process(false)


func _make_data() -> TrapData:
	var data := TrapData.new()
	data.damage = 10
	data.active_duration = 5.0
	data.rearm_duration = 7.0
	data.cycle_duration = 2.0
	return data


func _make_victim() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var health := Health.new()
	health.name = "Health"
	body.add_child(health)
	add_child_autofree(body)
	return body


func _hp(body: Node) -> int:
	return Health.of(body).current_health


func test_active_time_rounds_up_to_whole_cycles() -> void:
	assert_almost_eq(Trap.active_time(_trap.data), 6.0, 0.001)
	_trap.data.active_duration = 6.0
	assert_almost_eq(Trap.active_time(_trap.data), 6.0, 0.001)


func test_runs_through_every_phase() -> void:
	watch_signals(_trap)
	assert_true(_trap.trigger())
	assert_eq(_trap.get_phase(), Trap.Phase.ACTIVE)
	_trap.advance(5.9)
	assert_eq(_trap.get_phase(), Trap.Phase.ACTIVE)
	_trap.advance(0.2)
	assert_eq(_trap.get_phase(), Trap.Phase.REARMING)
	_trap.advance(7.0)
	assert_eq(_trap.get_phase(), Trap.Phase.READY)
	assert_true(_trap.is_ready())
	assert_signal_emit_count(_trap, "phase_changed", 3)


func test_trigger_is_ignored_while_busy() -> void:
	_trap.trigger()
	_trap.advance(5.0)
	assert_false(_trap.trigger())
	_trap.advance(1.5)
	assert_eq(_trap.get_phase(), Trap.Phase.REARMING, "a second trigger must not extend ACTIVE")
	assert_false(_trap.trigger())
	_trap.advance(6.6)
	assert_eq(_trap.get_phase(), Trap.Phase.READY, "a trigger must not extend REARMING")


func test_long_frame_carries_time_over() -> void:
	_trap.trigger()
	_trap.advance(8.0)
	assert_eq(_trap.get_phase(), Trap.Phase.REARMING)
	_trap.advance(5.0)
	assert_eq(_trap.get_phase(), Trap.Phase.READY)


func test_strike_hits_once_until_next_strike() -> void:
	var body := _make_victim()
	_trap.trigger()
	_trap.strike(body)
	_trap.strike(body)
	assert_eq(_hp(body), 90)
	_trap.advance(2.0)
	_trap.strike(body)
	assert_eq(_hp(body), 80)


func test_strike_is_harmless_when_not_active() -> void:
	var body := _make_victim()
	_trap.strike(body)
	_trap.trigger()
	_trap.advance(6.5)
	_trap.strike(body)
	assert_eq(_hp(body), 100)


func test_damage_has_no_source() -> void:
	var body := _make_victim()
	var health := Health.of(body)
	watch_signals(health)
	_trap.trigger()
	_trap.strike(body)
	assert_signal_emitted_with_parameters(health, "damaged", [10, null])


func test_freed_or_dead_victim_is_safe() -> void:
	var first := _make_victim()
	var second := _make_victim()
	_trap.data.damage = 100
	_trap.trigger()
	_trap.strike(first)
	assert_true(Health.of(first).is_dead())
	first.free()
	_trap.strike(second)
	assert_true(Health.of(second).is_dead())
	_trap.advance(2.0)
	_trap.strike(second)
	assert_eq(_hp(second), 0)


func test_body_without_health_is_ignored() -> void:
	var body := CharacterBody3D.new()
	add_child_autofree(body)
	_trap.trigger()
	_trap.strike(body)
	assert_eq(_trap.get_phase(), Trap.Phase.ACTIVE)


func test_missing_or_invalid_data_never_triggers() -> void:
	_trap.data.cycle_duration = 0.0
	assert_false(_trap.trigger())
	_trap.data = null
	assert_false(_trap.trigger())
	_trap.advance(1.0)
	assert_true(_trap.is_ready())
