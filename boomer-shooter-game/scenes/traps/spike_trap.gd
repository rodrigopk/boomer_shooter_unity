class_name SpikeTrap
extends Trap

## Floor spikes that thrust up through a plate once per cycle. They hurt while rising and
## while up, and are safe to cross while falling and down.

## Seconds for each part of a thrust. The rest of the cycle is spent down.
const RISE: float = 0.15
const HOLD: float = 0.6
const FALL: float = 0.35

@export var spikes: Node3D
@export var spike_height: float = 0.6
## How much of each tip still shows when the spikes are down, so the trap can be spotted.
@export var tip_height: float = 0.05


## How far out the spikes are, from 0 (down) to 1 (fully up).
static func extension(time: float) -> float:
	if time < RISE:
		return time / RISE
	return 1.0 - clampf((time - RISE - HOLD) / FALL, 0.0, 1.0)


func _pose(time: float) -> void:
	if spikes != null:
		spikes.position.y = lerpf(tip_height - spike_height, 0.0, extension(time))


func _is_dangerous(time: float) -> bool:
	return time < RISE + HOLD
