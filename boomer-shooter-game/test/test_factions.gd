extends GutTest

## Tests for the faction relationship matrix (ADR-0024). Pure static lookups, so
## no nodes or physics world are needed.

const FactionsScript = preload("res://scripts/factions.gd")


## A minimal stand-in for an actor that carries a faction (like Player / Enemy).
class FactionActor:
	extends Node
	var faction: int = 0


func test_same_faction_is_friendly() -> void:
	for f in FactionsScript.Faction.values():
		assert_eq(FactionsScript.relation(f, f), FactionsScript.Relation.FRIENDLY,
			"a faction should always be friendly to itself")


func test_player_is_hostile_to_both_enemy_factions() -> void:
	assert_true(FactionsScript.is_hostile(
		FactionsScript.Faction.PLAYER, FactionsScript.Faction.GOBLINOID),
		"player should be hostile to goblinoids")
	assert_true(FactionsScript.is_hostile(
		FactionsScript.Faction.PLAYER, FactionsScript.Faction.CULTIST),
		"player should be hostile to cultists")


func test_goblinoid_and_cultist_are_neutral() -> void:
	assert_true(FactionsScript.is_neutral(
		FactionsScript.Faction.GOBLINOID, FactionsScript.Faction.CULTIST),
		"goblinoids and cultists should be neutral to each other")


func test_relation_is_symmetric() -> void:
	for a in FactionsScript.Faction.values():
		for b in FactionsScript.Faction.values():
			assert_eq(FactionsScript.relation(a, b), FactionsScript.relation(b, a),
				"relation(a,b) should equal relation(b,a)")


func test_group_name_is_distinct_per_faction() -> void:
	var names := {}
	for f in FactionsScript.Faction.values():
		names[FactionsScript.group_name(f)] = true
	assert_eq(names.size(), FactionsScript.Faction.values().size(),
		"each faction should map to a distinct group name")


func test_of_reads_faction_property() -> void:
	var actor := FactionActor.new()
	actor.faction = FactionsScript.Faction.CULTIST
	add_child_autofree(actor)
	assert_eq(FactionsScript.of(actor), FactionsScript.Faction.CULTIST,
		"of() should read an actor's faction property")


func test_of_returns_minus_one_for_factionless() -> void:
	assert_eq(FactionsScript.of(null), -1, "of(null) should be -1")
	var plain := Node.new()
	add_child_autofree(plain)
	assert_eq(FactionsScript.of(plain), -1, "of() should be -1 for a node with no faction")
