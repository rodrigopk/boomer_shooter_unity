class_name SpellProgress
extends RefCounted

## One spell's experience during a run (ADR-0034). The shared SpellData stays an
## immutable template that enemies also use; what the player has learned lives here.

## Total experience needed to reach each level: index 0 is level 1.
const LEVEL_XP: Array[int] = [0, 100, 250, 450, 700]
## Largest random aim error per level, in degrees. Same indexing as LEVEL_XP.
const DRIFT_DEG: Array[float] = [8.0, 5.5, 3.5, 1.5, 0.0]

var spell: SpellData = null
var xp: int = 0


static func make(p_spell: SpellData, p_xp: int = 0) -> SpellProgress:
	var progress := SpellProgress.new()
	progress.spell = p_spell
	progress.xp = p_xp
	return progress


## Current level, starting at 1.
func level() -> int:
	var reached: int = 1
	for i: int in range(LEVEL_XP.size()):
		if xp >= LEVEL_XP[i]:
			reached = i + 1
	return reached


## Adds experience. Returns true when this reaches a new level.
func add_xp(amount: int) -> bool:
	if amount <= 0:
		return false
	var before: int = level()
	xp += amount
	return level() > before


## Largest aim error in radians at the current level.
func drift() -> float:
	return deg_to_rad(DRIFT_DEG[level() - 1]) * spell.drift_multiplier


## Progress from the current level to the next, in [0, 1]. Full at the top level.
func level_fraction() -> float:
	var reached: int = level()
	if reached == LEVEL_XP.size():
		return 1.0
	return inverse_lerp(float(LEVEL_XP[reached - 1]), float(LEVEL_XP[reached]), float(xp))
