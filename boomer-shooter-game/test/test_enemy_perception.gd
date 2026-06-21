extends GutTest

## Tests for the pure target-selection used by enemy perception (ADR-0024).
## Enemy.select_target is static and takes a plain list of candidate descriptors,
## so it is testable without a physics world — mirroring the tangential_velocity /
## in_cone convention (ADR-0021). The stateful glue (group scans, LOS rays, the
## throttle) is integration-tested by manual playtest, like the rest of enemy.gd.

const EnemyScript = preload("res://scenes/enemies/enemy.gd")
const FactionsScript = preload("res://scripts/factions.gd")

const PLAYER := FactionsScript.Faction.PLAYER
const GOBLINOID := FactionsScript.Faction.GOBLINOID
const CULTIST := FactionsScript.Faction.CULTIST


func _candidate(faction: int, pos: Vector3, has_los: bool = true, dead: bool = false) -> Dictionary:
	return {"faction": faction, "pos": pos, "has_los": has_los, "dead": dead, "node": null}


func test_picks_nearest_hostile_in_sight_and_range() -> void:
	# A goblinoid sees a player at 5m and another at 12m; the nearer one wins.
	var candidates := [
		_candidate(PLAYER, Vector3(12.0, 0.0, 0.0)),
		_candidate(PLAYER, Vector3(5.0, 0.0, 0.0)),
	]
	var index := EnemyScript.select_target(GOBLINOID, Vector3.ZERO, 20.0, candidates)
	assert_eq(index, 1, "the nearer hostile should be selected")


func test_ignores_non_hostile_factions() -> void:
	# Goblinoid ↔ cultist is neutral, goblinoid ↔ goblinoid friendly — neither is a target.
	var candidates := [
		_candidate(CULTIST, Vector3(3.0, 0.0, 0.0)),
		_candidate(GOBLINOID, Vector3(2.0, 0.0, 0.0)),
	]
	var index := EnemyScript.select_target(GOBLINOID, Vector3.ZERO, 20.0, candidates)
	assert_eq(index, -1, "neutral and friendly candidates should never be targeted")


func test_ignores_targets_out_of_range() -> void:
	var candidates := [_candidate(PLAYER, Vector3(30.0, 0.0, 0.0))]
	var index := EnemyScript.select_target(GOBLINOID, Vector3.ZERO, 20.0, candidates)
	assert_eq(index, -1, "a hostile beyond detection range should not be targeted")


func test_ignores_targets_without_line_of_sight() -> void:
	var candidates := [_candidate(PLAYER, Vector3(5.0, 0.0, 0.0), false)]
	var index := EnemyScript.select_target(GOBLINOID, Vector3.ZERO, 20.0, candidates)
	assert_eq(index, -1, "a hostile behind cover (no LOS) should not be targeted")


func test_ignores_dead_targets() -> void:
	var candidates := [_candidate(PLAYER, Vector3(5.0, 0.0, 0.0), true, true)]
	var index := EnemyScript.select_target(GOBLINOID, Vector3.ZERO, 20.0, candidates)
	assert_eq(index, -1, "a dead hostile should not be targeted")


func test_returns_minus_one_when_no_candidates() -> void:
	var index := EnemyScript.select_target(GOBLINOID, Vector3.ZERO, 20.0, [])
	assert_eq(index, -1, "no candidates should yield no target")


func test_player_targets_nearest_of_either_enemy_faction() -> void:
	# The player is hostile to both enemy factions; nearest wins regardless of which.
	var candidates := [
		_candidate(GOBLINOID, Vector3(0.0, 0.0, 8.0)),
		_candidate(CULTIST, Vector3(0.0, 0.0, 3.0)),
	]
	var index := EnemyScript.select_target(PLAYER, Vector3.ZERO, 20.0, candidates)
	assert_eq(index, 1, "the nearer of two hostile enemy factions should be selected")
