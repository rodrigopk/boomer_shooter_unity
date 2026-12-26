class_name TrapData
extends Resource

## Tunable values for one kind of trap (ADR-0035). Values that depend on the room, such
## as a blade's arm length, are exports on the placed trap instead.

@export var display_name: String = ""
## HP lost per strike.
@export var damage: int = 0
## Minimum seconds the trap runs. It is rounded up to a whole number of cycles.
@export var active_duration: float = 30.0
## Seconds after stopping before the trap can be triggered again.
@export var rearm_duration: float = 90.0
## Seconds for one full motion, starting and ending at rest.
@export var cycle_duration: float = 2.0
