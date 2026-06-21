class_name Factions
extends Object

## Faction identities and the relationships between them (ADR-0024).
##
## This is a pure, stateless helper — NOT an autoload — exposed as static
## functions so any actor or AI state can ask "how do A and B relate?" without a
## node instance. Actors carry a `faction` (Faction enum) and join a per-faction
## group on _ready so perception can enumerate candidates cheaply.
##
## The whole relationship table lives in RELATIONS below, so a future reader sees
## every relationship in one place. Adding a faction is one enum entry + the rows
## that differ from the NEUTRAL default.

enum Faction { PLAYER, GOBLINOID, CULTIST }
enum Relation { FRIENDLY, NEUTRAL, HOSTILE }

## Number of factions — used to fold an unordered (a, b) pair into a single
## canonical integer key so the table needs only one entry per pair.
const FACTION_COUNT: int = 3

## Pairs that differ from the defaults. A faction is always FRIENDLY to itself
## (handled in relation()); any pair not listed here is NEUTRAL. Keys are the
## canonical pair key lo * FACTION_COUNT + hi (see _pair_key).
const RELATIONS: Dictionary = {
	Faction.PLAYER * FACTION_COUNT + Faction.GOBLINOID: Relation.HOSTILE,
	Faction.PLAYER * FACTION_COUNT + Faction.CULTIST: Relation.HOSTILE,
	Faction.GOBLINOID * FACTION_COUNT + Faction.CULTIST: Relation.NEUTRAL,
}


## Order-independent key for a pair of factions, so relation(a, b) == relation(b, a).
static func _pair_key(a: int, b: int) -> int:
	return mini(a, b) * FACTION_COUNT + maxi(a, b)


## The relationship between two factions. Same faction is always FRIENDLY; any
## unlisted pair is NEUTRAL.
static func relation(a: int, b: int) -> int:
	if a == b:
		return Relation.FRIENDLY
	return RELATIONS.get(_pair_key(a, b), Relation.NEUTRAL)


static func is_hostile(a: int, b: int) -> bool:
	return relation(a, b) == Relation.HOSTILE


static func is_friendly(a: int, b: int) -> bool:
	return relation(a, b) == Relation.FRIENDLY


static func is_neutral(a: int, b: int) -> bool:
	return relation(a, b) == Relation.NEUTRAL


## The scene-tree group name an actor of `faction` joins, so perception can list
## members of a given faction via get_nodes_in_group (mirrors the "player" group).
static func group_name(faction: int) -> String:
	return "faction_%d" % faction


## Reads the faction of an actor node, or -1 if it has none (e.g. world geometry,
## or a damage source with no allegiance). Used to resolve who dealt damage.
static func of(actor: Object) -> int:
	if actor != null and "faction" in actor:
		return actor.faction
	return -1
