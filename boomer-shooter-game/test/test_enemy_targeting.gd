extends GutTest

## Tests for the Enemy faction reaction & targeting contract (ADR-0024). The pure
## perception helper (select_target) is covered in test_enemy_perception.gd; this
## file covers the runtime methods that turn perception and incoming damage into
## aggro, sticky pursuit, and combat state transitions:
##   track_target, acquire_target/lose_target, get_target, combat_entry_state,
##   is_at_peace, _on_attacked, _on_faction_engaged.
##
## These need a fully-readied enemy (the state machine is built in _ready and the
## @onready Health/Hitbox children must exist), so each test instantiates the enemy
## scene and add_child_autofrees it for a real tree + physics world — the same
## approach test_cone_area.gd / test_projectile.gd use for tree-dependent flows.

const EnemyScene = preload("res://scenes/enemies/enemy.tscn")
const EnemyDataScript = preload("res://scripts/data/enemy_data.gd")
const SpellDataScript = preload("res://scripts/data/spell_data.gd")
const HealthScript = preload("res://scripts/components/health.gd")
const F = preload("res://scripts/factions.gd").Faction


## A minimal world actor that carries a faction (like the player and enemies do)
## so Factions.of() can resolve it, with a Health child so Enemy.get_target()'s
## death check can run. Stands in for "the player" or "an ally" without dragging
## in their full scenes.
class Actor:
	extends Node3D
	var faction: int = -1


func _make_enemy(ranged: bool) -> Enemy:
	var d := EnemyDataScript.new()
	d.display_name = "Test Enemy"
	d.max_health = 50
	d.move_speed = 3.0
	d.damage = 10
	d.detection_range = 20.0
	d.faction = F.GOBLINOID
	# patrol_axis_max_length left 0 so _ready skips the spawn raycast probe.
	if ranged:
		d.spell = SpellDataScript.new()  # a spell makes the enemy a ranged caster
		d.attack_range = 12.0
		d.preferred_distance = 8.0
		d.attack_cooldown = 2.0
	var e := EnemyScene.instantiate() as Enemy
	e.data = d  # override the scene default before _ready runs
	add_child_autofree(e)
	return e


func _make_actor(faction: int, alive: bool = true) -> Node3D:
	var a := Actor.new()
	a.faction = faction
	a.name = "Actor"
	var h := HealthScript.new()
	h.name = "Health"
	h.max_health = 10  # set before _ready so it seeds current_health to 10, not 0
	a.add_child(h)
	add_child_autofree(a)
	if not alive:
		h.take_damage(10)  # drop to 0 → is_dead()
	return a


# ── track_target: sticky pursuit grace period ─────────────────────────────────

func test_track_target_grace_period() -> void:
	var e := _make_enemy(false)
	var foe := _make_actor(F.PLAYER)
	e.acquire_target(foe)

	assert_true(e.track_target(1.0, true), "in range → still tracking")
	# Out of range but under LOSE_TARGET_TIME (4.0s): keeps pursuing.
	assert_true(e.track_target(2.0, false), "out of range but within grace → still tracking")
	assert_true(e.track_target(1.0, false), "3.0s out of range is still within grace")
	# Coming back in range resets the grace accumulator.
	assert_true(e.track_target(0.1, true), "back in range resets the grace timer")
	assert_true(e.track_target(3.9, false), "3.9s after reset is still within grace")
	assert_false(e.track_target(0.2, false), "past LOSE_TARGET_TIME → give up")
	assert_null(e.get_target(), "giving up clears the target (de-aggro)")


# ── acquire_target / lose_target ──────────────────────────────────────────────

func test_acquire_sets_target_and_rallies_allies_once() -> void:
	var e := _make_enemy(false)
	var foe := _make_actor(F.PLAYER)
	watch_signals(EventBus)
	e.acquire_target(foe)
	assert_eq(e.get_target(), foe, "acquiring sets the combat target")
	# Re-acquiring the SAME target is guarded — the rally fires once per engagement.
	e.acquire_target(foe)
	assert_signal_emit_count(EventBus, "faction_engaged", 1,
		"faction_engaged is emitted once per engagement, not every frame")


func test_acquire_null_is_a_noop() -> void:
	var e := _make_enemy(false)
	e.acquire_target(null)
	assert_null(e.get_target(), "acquiring null leaves the enemy without a target")


func test_lose_target_clears_the_target() -> void:
	var e := _make_enemy(false)
	e.acquire_target(_make_actor(F.PLAYER))
	e.lose_target()
	assert_null(e.get_target(), "lose_target clears the current target")


# ── get_target: null-safety ───────────────────────────────────────────────────

func test_get_target_returns_a_live_target() -> void:
	var e := _make_enemy(false)
	var foe := _make_actor(F.PLAYER)
	e._target = foe
	assert_eq(e.get_target(), foe, "a live, in-tree target is returned")


func test_get_target_drops_a_dead_target() -> void:
	var e := _make_enemy(false)
	var foe := _make_actor(F.PLAYER, false)  # Health is dead
	e._target = foe
	assert_null(e.get_target(), "a dead target is dropped (de-aggro)")


func test_get_target_drops_a_freed_target() -> void:
	var e := _make_enemy(false)
	var foe := _make_actor(F.PLAYER)
	e._target = foe
	foe.free()
	assert_null(e.get_target(), "a freed/invalid target is dropped")


func test_get_target_drops_an_out_of_tree_target() -> void:
	var e := _make_enemy(false)
	var foe := Actor.new()
	foe.faction = F.PLAYER
	autofree(foe)  # never added to the tree
	e._target = foe
	assert_null(e.get_target(), "a target that has left the tree is dropped")


# ── combat_entry_state / is_at_peace ──────────────────────────────────────────

func test_combat_entry_state_by_archetype() -> void:
	assert_eq(_make_enemy(false).combat_entry_state(), "chase",
		"melee chasers close in")
	assert_eq(_make_enemy(true).combat_entry_state(), "reposition",
		"ranged casters reposition-and-fire")


func test_is_at_peace_until_a_target_is_acquired() -> void:
	var e := _make_enemy(false)
	assert_true(e.is_at_peace(), "an idle enemy with no target is at peace")
	e.acquire_target(_make_actor(F.PLAYER))
	assert_false(e.is_at_peace(), "an acquired target ends the peace")


# ── _on_attacked: aggro rules ─────────────────────────────────────────────────

func test_attacked_by_hostile_melee_chases() -> void:
	var e := _make_enemy(false)
	var attacker := _make_actor(F.PLAYER)
	e._on_attacked(10, attacker)
	assert_eq(e.get_target(), attacker, "a hostile attacker becomes the target")
	assert_eq(e._current_state_name, "chase", "a melee enemy at peace chases its attacker")


func test_attacked_by_hostile_ranged_flees() -> void:
	var e := _make_enemy(true)
	var attacker := _make_actor(F.PLAYER)
	e._on_attacked(10, attacker)
	assert_eq(e.get_target(), attacker, "a hostile attacker becomes the target")
	assert_eq(e._current_state_name, "flee", "a ranged caster breaks off to cover when hit")


func test_friendly_fire_does_not_aggro() -> void:
	var e := _make_enemy(false)  # GOBLINOID
	var ally := _make_actor(F.GOBLINOID)  # same faction → friendly
	e._on_attacked(10, ally)
	assert_null(e.get_target(), "friendly fire must never turn allies hostile")
	assert_eq(e._current_state_name, "idle", "the enemy stays at peace after friendly fire")


# ── _on_faction_engaged: assist behaviour ─────────────────────────────────────

func test_peaceful_ally_assists_a_nearby_friendly() -> void:
	var e := _make_enemy(false)  # melee, at the origin, at peace
	var ally := _make_actor(F.GOBLINOID)  # the friendly that engaged
	var foe := _make_actor(F.PLAYER)      # at the origin → within ASSIST_RADIUS
	e._on_faction_engaged(ally, foe)
	assert_eq(e.get_target(), foe, "a peaceful ally joins a friendly's fight")
	assert_eq(e._current_state_name, "chase", "and enters its combat entry state")


func test_assist_ignored_when_target_out_of_range() -> void:
	var e := _make_enemy(false)
	var ally := _make_actor(F.GOBLINOID)
	var foe := _make_actor(F.PLAYER)
	foe.global_position = Vector3(100.0, 0.0, 0.0)  # beyond ASSIST_RADIUS (16m)
	e._on_faction_engaged(ally, foe)
	assert_null(e.get_target(), "a distant fight is not joined")
	assert_eq(e._current_state_name, "idle", "the enemy stays at peace")


func test_assist_ignored_for_non_friendly_engager() -> void:
	var e := _make_enemy(false)  # GOBLINOID
	var neutral := _make_actor(F.CULTIST)  # goblinoid ↔ cultist is neutral
	var foe := _make_actor(F.PLAYER)
	e._on_faction_engaged(neutral, foe)
	assert_null(e.get_target(), "an enemy only assists friendly-faction members")


func test_assist_ignored_when_already_in_combat() -> void:
	var e := _make_enemy(false)
	var first := _make_actor(F.PLAYER)
	e.acquire_target(first)  # already engaged → not at peace
	var ally := _make_actor(F.GOBLINOID)
	var foe := _make_actor(F.PLAYER)
	e._on_faction_engaged(ally, foe)
	assert_eq(e.get_target(), first, "a busy enemy ignores assist calls and keeps its target")


func test_assist_ignores_own_engagement() -> void:
	var e := _make_enemy(false)
	var foe := _make_actor(F.PLAYER)
	e._on_faction_engaged(e, foe)  # actor == self
	assert_null(e.get_target(), "an enemy does not assist its own engagement")
