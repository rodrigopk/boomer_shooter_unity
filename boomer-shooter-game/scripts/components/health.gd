class_name Health
extends Node

## What a hit looks like on screen (ADR-0036). It never changes how much damage is dealt.
enum DamageKind { CUT, SHOCK, IMPACT }

signal health_changed(current: int, max_health: int)
## Emitted whenever a positive amount of damage lands (before any death). Lets
## actors react to being hit — e.g. an enemy fleeing to cover (ADR-0021) or
## aggroing whoever shot it (ADR-0024). `source` is the actor that dealt the
## damage, or null when unknown.
signal damaged(amount: int, source: Node)
signal died

@export var max_health: int = 100
var current_health: int
## Set only by the lethal hit, before the death signal is emitted.
var death_frames: SpriteFrames
## The kind of the hit being announced. Read it only while handling `damaged`: a newer hit
## replaces it.
var last_damage_kind: DamageKind = DamageKind.CUT
var _is_dead: bool = false


## Resolves the Health component on a hit body (or null). Centralizes the
## "Health" child-name convention so damage systems don't each hardcode it —
## see ADR-0018. A rename now changes this one line.
static func of(body: Node) -> Health:
	return body.get_node_or_null("Health") as Health


func _ready() -> void:
	current_health = max_health


## Applies damage. `source` is the actor that dealt it (passed by projectiles,
## cones, and melee per ADR-0024) so the victim can react to who hit it; it
## defaults to null, keeping every existing caller valid. `kind` picks the look only.
func take_damage(amount: int, source: Node = null, enemy_death_frames: SpriteFrames = null,
		kind: DamageKind = DamageKind.CUT) -> void:
	# Guard: ignore non-positive damage
	if amount <= 0:
		return

	# Guard: do not re-emit died signal if already dead
	if _is_dead:
		return

	# Reduce health, clamped to min 0
	current_health = max(0, current_health - amount)
	var lethal: bool = current_health == 0
	if lethal:
		_is_dead = true
		death_frames = enemy_death_frames
	last_damage_kind = kind
	health_changed.emit(current_health, max_health)
	damaged.emit(amount, source)

	if lethal:
		died.emit()
		if get_parent() != null:
			Log.info("Health", "%s died" % get_parent().name)


func heal(amount: int) -> void:
	# Guard: ignore non-positive healing
	if amount <= 0:
		return

	# Guard: do not heal when dead
	if _is_dead:
		return

	# Increase health, clamped to max
	current_health = min(max_health, current_health + amount)
	health_changed.emit(current_health, max_health)


func is_dead() -> bool:
	return _is_dead
