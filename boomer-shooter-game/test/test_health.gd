extends GutTest

# Preload forces the script into scope regardless of class registry state.
const HealthScript = preload("res://scripts/components/health.gd")


func test_health_initializes_current_to_max() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	# After _ready, current_health should equal max_health
	assert_eq(health.current_health, 100, "current_health should initialize to max_health")


func test_take_damage_reduces_health() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	health.take_damage(30)
	assert_eq(health.current_health, 70, "taking 30 damage from 100 should leave 70")


func test_take_damage_clamps_at_zero() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	health.take_damage(200)
	assert_eq(health.current_health, 0, "damage should clamp at 0, not go negative")


func test_take_damage_emits_health_changed() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	watch_signals(health)
	health.take_damage(30)
	assert_signal_emitted(health, "health_changed", "health_changed should emit when taking damage")


func test_take_damage_emits_damaged_with_amount_and_null_source() -> void:
	# Enemies react to being shot (e.g. flee to cover) by listening to `damaged`.
	# With no source passed, the second param is null (ADR-0024 keeps it optional).
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	watch_signals(health)
	health.take_damage(30)
	# 4th arg is the emission index (default -1 = most recent), not a message.
	assert_signal_emitted_with_parameters(health, "damaged", [30, null])


func test_take_damage_emits_damaged_with_source() -> void:
	# The attacker is carried through so the victim can aggro it (ADR-0024).
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	var attacker := Node.new()
	add_child_autofree(attacker)
	watch_signals(health)
	health.take_damage(30, attacker)
	assert_signal_emitted_with_parameters(health, "damaged", [30, attacker])


func test_non_positive_damage_does_not_emit_damaged() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	watch_signals(health)
	health.take_damage(0)
	health.take_damage(-5)
	assert_signal_not_emitted(health, "damaged", "non-positive damage should not emit damaged")


func test_take_damage_to_zero_emits_died() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	watch_signals(health)
	health.take_damage(100)
	assert_signal_emitted(health, "died", "died signal should emit when health reaches 0")


func test_take_damage_after_death_does_not_re_emit_died() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	# First, bring health to 0
	health.take_damage(100)
	# Now watch signals for the second take_damage call
	watch_signals(health)
	health.take_damage(50)
	assert_signal_not_emitted(health, "died", "died should not emit a second time after death")


func test_take_damage_ignores_non_positive_amount() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	watch_signals(health)
	health.take_damage(0)
	health.take_damage(-5)
	assert_signal_not_emitted(
		health,
		"health_changed",
		"non-positive damage amounts should not emit signals"
	)
	assert_eq(health.current_health, 100, "health should remain unchanged")


func test_heal_increases_health() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	health.take_damage(50)
	health.heal(20)
	assert_eq(health.current_health, 70, "healing 20 from 50 should give 70")


func test_heal_clamps_at_max() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	health.take_damage(50)
	health.heal(200)
	assert_eq(health.current_health, 100, "heal should clamp at max_health")


func test_heal_emits_health_changed() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	health.take_damage(50)
	watch_signals(health)
	health.heal(20)
	assert_signal_emitted(health, "health_changed", "heal should emit health_changed")


func test_heal_does_nothing_when_dead() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	health.take_damage(100)
	watch_signals(health)
	health.heal(50)
	assert_eq(health.current_health, 0, "healing when dead should not increase health")
	assert_signal_not_emitted(health, "health_changed", "healing when dead should not emit signals")


func test_heal_ignores_non_positive_amount() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	health.take_damage(50)
	watch_signals(health)
	health.heal(0)
	health.heal(-5)
	assert_signal_not_emitted(health, "health_changed", "non-positive heal amounts should not emit")
	assert_eq(health.current_health, 50, "health should remain unchanged")


func test_is_dead_false_initially() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	assert_false(health.is_dead(), "is_dead should be false initially")


func test_is_dead_true_after_lethal_damage() -> void:
	var health := HealthScript.new()
	health.max_health = 100
	add_child_autofree(health)
	health.take_damage(100)
	assert_true(health.is_dead(), "is_dead should be true after lethal damage")


# ── Health.of() resolver (ADR-0018) ───────────────────────────────────────────

func test_of_finds_child_health_component() -> void:
	# A body with a child node literally named "Health" — the convention the
	# damage systems rely on. Health.of() centralizes that lookup.
	var body := Node3D.new()
	add_child_autofree(body)
	var health := HealthScript.new()
	health.name = "Health"
	body.add_child(health)
	assert_eq(HealthScript.of(body), health, "of() should return the body's Health child")


func test_of_returns_null_when_no_health_child() -> void:
	var body := Node3D.new()
	add_child_autofree(body)
	assert_null(HealthScript.of(body), "of() should return null when the body has no Health child")


# ── damage kind (ADR-0036) ────────────────────────────────────────────────────

func test_damage_is_a_cut_unless_told_otherwise() -> void:
	var health := Health.new()
	add_child_autofree(health)
	health.take_damage(10, null, null, Health.DamageKind.SHOCK)
	assert_eq(health.last_damage_kind, Health.DamageKind.SHOCK)
	health.take_damage(10)
	assert_eq(health.last_damage_kind, Health.DamageKind.CUT)
	assert_eq(health.current_health, 80, "the kind never changes the amount")


func test_damage_kind_is_set_before_damaged_fires() -> void:
	var health := Health.new()
	add_child_autofree(health)
	var seen: Array[int] = []
	health.damaged.connect(func(_amount: int, _source: Node) -> void: seen.append(health.last_damage_kind))
	health.take_damage(10, null, null, Health.DamageKind.IMPACT)
	assert_eq(seen, [Health.DamageKind.IMPACT] as Array[int])


func test_ignored_damage_keeps_the_last_kind() -> void:
	var health := Health.new()
	add_child_autofree(health)
	health.take_damage(10, null, null, Health.DamageKind.SHOCK)
	health.take_damage(0, null, null, Health.DamageKind.IMPACT)
	assert_eq(health.last_damage_kind, Health.DamageKind.SHOCK)
