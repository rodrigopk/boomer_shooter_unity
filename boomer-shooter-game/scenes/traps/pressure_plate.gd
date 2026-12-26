class_name PressurePlate
extends Node3D

## A floor plate that fires its linked traps when an actor steps onto it (ADR-0035). It
## stays sunk until every linked trap is ready again. It has no timer of its own: it reads
## the traps' phases, so plates that share a trap always agree.

@export var traps: Array[Trap] = []
@export var trigger_area: Area3D
@export var plate_mesh: Node3D
@export var click_sound: AudioStreamPlayer3D
## How far the plate moves down when pressed, in metres.
@export var sink_depth: float = 0.07

var _raised_y: float = 0.0
var _shown_sunk: bool = false


func _ready() -> void:
	if plate_mesh != null:
		_raised_y = plate_mesh.position.y
	if trigger_area != null:
		# Only stepping onto the plate emits this, so standing on it as it rises is safe.
		trigger_area.body_entered.connect(press)
	var linked: int = 0
	for trap: Trap in traps:
		if trap != null:
			trap.phase_changed.connect(_on_trap_phase_changed)
			linked += 1
	if linked == 0:
		Log.warn("PressurePlate", "%s has no linked traps" % name)


## Fires the linked traps, unless the plate is sunk or `body` isn't an actor.
func press(body: Node3D) -> void:
	if is_sunk() or Health.of(body) == null:
		return
	Log.info("PressurePlate", "%s pressed by %s" % [name, body.name])
	for trap: Trap in traps:
		if is_instance_valid(trap):
			trap.trigger()


## True while any linked trap is running or rearming.
func is_sunk() -> bool:
	for trap: Trap in traps:
		if is_instance_valid(trap) and not trap.is_ready():
			return true
	return false


func _on_trap_phase_changed(_phase: Trap.Phase) -> void:
	var sunk: bool = is_sunk()
	if sunk == _shown_sunk:
		return
	_shown_sunk = sunk
	if plate_mesh != null:
		plate_mesh.position.y = _raised_y - (sink_depth if sunk else 0.0)
	if click_sound != null:
		click_sound.play()
