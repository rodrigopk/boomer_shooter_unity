class_name WandQuality
extends RefCounted

## Wand quality tiers and their tuning, per ADR-0023. Modelled as an enum + a single
## constants table (not .tres resources) because there are exactly three fixed tiers
## with scalar modifiers. A wand's quality scales its damage, charge count, and accuracy.

enum Quality { REGULAR, SUPERIOR, DEFECTIVE }

## Spawn weights. Regular dominates; Superior is the rare upside, Defective the common
## downside. quality_for_roll() consumes these as cumulative bands in this order:
## REGULAR (0.85) → DEFECTIVE (0.10) → SUPERIOR (0.05).
const WEIGHT_REGULAR: float = 0.85
const WEIGHT_DEFECTIVE: float = 0.10
# Superior is the remainder (0.05).

const DAMAGE_MULT: Dictionary = {
	Quality.REGULAR: 1.0,
	Quality.SUPERIOR: 1.5,
	Quality.DEFECTIVE: 0.6,
}

## Charge ranges per tier. Superior always rolls the maximum (50); Regular/Defective
## roll within [20, 50].
const CHARGE_MIN: Dictionary = {
	Quality.REGULAR: 20,
	Quality.SUPERIOR: 50,
	Quality.DEFECTIVE: 20,
}
const CHARGE_MAX: Dictionary = {
	Quality.REGULAR: 50,
	Quality.SUPERIOR: 50,
	Quality.DEFECTIVE: 50,
}

## Random aim drift in radians applied to Defective wands; Regular/Superior are precise.
const ACCURACY_DRIFT: Dictionary = {
	Quality.REGULAR: 0.0,
	Quality.SUPERIOR: 0.0,
	Quality.DEFECTIVE: deg_to_rad(8.0),
}

const LABELS: Dictionary = {
	Quality.REGULAR: "",
	Quality.SUPERIOR: "Superior",
	Quality.DEFECTIVE: "Defective",
}


## Maps a roll in [0, 1) to a quality using the cumulative spawn-weight bands. Pure —
## unit-testable without RNG (mirrors the pure-static pattern in projectile.gd).
static func quality_for_roll(roll: float) -> int:
	if roll < WEIGHT_REGULAR:
		return Quality.REGULAR
	if roll < WEIGHT_REGULAR + WEIGHT_DEFECTIVE:
		return Quality.DEFECTIVE
	return Quality.SUPERIOR


## Rolls a random quality using the weighted bands.
static func roll_quality() -> int:
	return quality_for_roll(randf())


## Rolls a charge count within the tier's range (inclusive).
static func roll_charges(quality: int) -> int:
	return randi_range(int(CHARGE_MIN[quality]), int(CHARGE_MAX[quality]))


static func damage_mult(quality: int) -> float:
	return float(DAMAGE_MULT[quality])


static func accuracy_drift(quality: int) -> float:
	return float(ACCURACY_DRIFT[quality])


## Human-readable tier suffix. Empty for Regular so a baseline wand shows just its
## spell name in the HUD.
static func label(quality: int) -> String:
	return String(LABELS[quality])
