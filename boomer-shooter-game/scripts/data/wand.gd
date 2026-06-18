class_name Wand
extends RefCounted

## A runtime wand instance: a spell template + a quality tier + remaining charges
## (ADR-0023). Deliberately NOT a node or a Resource so it can be held by the bag,
## carried by a dropped-wand pickup, and read by the HUD without scene coupling. The
## shared SpellData stays the immutable template; per-instance mutable state lives here.

var spell: SpellData = null
var quality: int = WandQuality.Quality.REGULAR
var charges: int = 0


## Damage of a single cast, after the quality multiplier (rounded to an int).
func effective_damage() -> int:
	if spell == null:
		return 0
	return int(round(spell.damage * WandQuality.damage_mult(quality)))


## Aim drift in radians applied when firing (non-zero only for Defective wands).
func accuracy_drift() -> float:
	return WandQuality.accuracy_drift(quality)


func is_spent() -> bool:
	return charges <= 0


## "Firebolt" for a Regular wand, "Firebolt — Superior" / "Firebolt — Defective"
## otherwise. Used by the HUD wand-name label.
func display_name() -> String:
	var base: String = spell.display_name if spell != null else ""
	var suffix: String = WandQuality.label(quality)
	if suffix.is_empty():
		return base
	return "%s — %s" % [base, suffix]


## Builds a wand explicitly. Handy for tests and for deterministic construction.
static func make(p_spell: SpellData, p_quality: int, p_charges: int) -> Wand:
	var wand := Wand.new()
	wand.spell = p_spell
	wand.quality = p_quality
	wand.charges = p_charges
	return wand


## Draws a random wand: a random spell from the pool, a weighted-random quality, and a
## quality-appropriate charge count. Returns null if the pool is empty.
static func random(pool: Array[SpellData]) -> Wand:
	if pool.is_empty():
		return null
	var spell: SpellData = pool[randi() % pool.size()]
	var quality: int = WandQuality.roll_quality()
	var charges: int = WandQuality.roll_charges(quality)
	return make(spell, quality, charges)
