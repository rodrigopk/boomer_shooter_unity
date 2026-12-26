class_name Trap
extends Node3D

## Shared life cycle and damage for every trap kind (ADR-0035): ready → active →
## rearming → ready. A trap kind extends this with its motion (_pose) and the moments
## when it can hurt (_is_dangerous).

enum Phase { READY, ACTIVE, REARMING }

signal phase_changed(phase: Phase)

@export var data: TrapData
## Moves with the dangerous part. Masks player + enemy and sits on no layer (ADR-0010).
@export var hazard: Area3D
## Played at the start of each strike.
@export var motion_sound: AudioStreamPlayer3D
@export var hit_sound: AudioStreamPlayer3D

var _phase: Phase = Phase.READY
## Seconds spent in the current phase.
var _elapsed: float = 0.0
var _strike_index: int = 0
## Instance IDs already hit by the current strike. IDs stay safe when a victim is freed.
var _victims: Dictionary[int, bool] = {}
## Victims carried into this strike because they were still touching the hazard. They are
## forgotten, and can be hit again, once they stop touching it.
var _carried: Array[int] = []


func _ready() -> void:
	if not _has_valid_data():
		Log.warn("Trap", "%s has no usable data, so it will never trigger" % name)
	_pose(0.0)


func _physics_process(delta: float) -> void:
	advance(delta)
	if hazard == null or not _can_hurt():
		return
	var bodies: Array[Node3D] = hazard.get_overlapping_bodies()
	_release_carried(bodies)
	# Poll rather than wait for body_entered: someone standing still where spikes rise
	# is already inside the area and would never "enter" it.
	for body: Node3D in bodies:
		strike(body)


## Starts the trap. Returns false while it is running, rearming or has no usable data.
func trigger() -> bool:
	if not is_ready() or not _has_valid_data():
		return false
	_enter(Phase.ACTIVE)
	return true


func is_ready() -> bool:
	return _phase == Phase.READY


func get_phase() -> Phase:
	return _phase


## Moves time forward. A step longer than the current phase carries over into the next.
func advance(delta: float) -> void:
	var remaining: float = delta
	while remaining > 0.0 and not is_ready() and _has_valid_data():
		var limit: float = active_time(data) if _phase == Phase.ACTIVE else data.rearm_duration
		var left: float = maxf(limit - _elapsed, 0.0)
		if remaining >= left:
			remaining -= left
			_enter(Phase.REARMING if _phase == Phase.ACTIVE else Phase.READY)
		else:
			_elapsed += remaining
			remaining = 0.0
	if _phase == Phase.ACTIVE:
		_update_strike()
		_pose(_cycle_time())


## Hurts `body` unless this strike already has. The damage has no source, so enemies
## don't blame anyone for it.
func strike(body: Node3D) -> void:
	if not _can_hurt():
		return
	var health: Health = Health.of(body)
	var id: int = body.get_instance_id()
	if health == null or health.is_dead() or _victims.has(id):
		return
	_victims[id] = true
	if hit_sound != null:
		hit_sound.play()
	Log.debug("Trap", "%s hit %s for %d" % [name, body.name, data.damage])
	var health_before: int = health.current_health
	health.take_damage(data.damage)
	# The player's ScreenDamage shows their hits (ADR-0036).
	if health.current_health < health_before and not body.is_in_group("player"):
		Bleeding.start(body)


## The active duration rounded up to whole cycles, so a trap always stops at rest.
static func active_time(trap_data: TrapData) -> float:
	return ceilf(trap_data.active_duration / trap_data.cycle_duration) * trap_data.cycle_duration


## Places the moving parts for a time within the cycle, in seconds. 0 is the rest pose.
func _pose(_time: float) -> void:
	pass


## Whether the trap can hurt at a time within the cycle, in seconds.
func _is_dangerous(_time: float) -> bool:
	return true


func _strikes_per_cycle() -> int:
	return 1


## Whether a strike spares anyone already touching the hazard when it starts. For hazards
## that turn round in place, where one touch would otherwise count as two strikes.
func _spares_touching() -> bool:
	return false


func _can_hurt() -> bool:
	return _phase == Phase.ACTIVE and _has_valid_data() and _is_dangerous(_cycle_time())


func _cycle_time() -> float:
	return fmod(_elapsed, data.cycle_duration)


func _has_valid_data() -> bool:
	return data != null and data.cycle_duration > 0.0


func _enter(phase: Phase) -> void:
	_phase = phase
	_elapsed = 0.0
	if phase == Phase.ACTIVE:
		_start_strike(0)
	_pose(0.0)
	Log.info("Trap", "%s is %s" % [name, Phase.keys()[phase]])
	phase_changed.emit(phase)


func _update_strike() -> void:
	var index: int = floori(_elapsed * _strikes_per_cycle() / data.cycle_duration)
	if index != _strike_index:
		_start_strike(index)


func _start_strike(index: int) -> void:
	_strike_index = index
	_victims.clear()
	_carried.clear()
	if _spares_touching() and hazard != null and hazard.is_inside_tree():
		for body: Node3D in hazard.get_overlapping_bodies():
			_carried.append(body.get_instance_id())
			_victims[body.get_instance_id()] = true
	if motion_sound != null:
		motion_sound.play()


func _release_carried(touching: Array[Node3D]) -> void:
	if _carried.is_empty():
		return
	var ids: Array = touching.map(func(body: Node3D) -> int: return body.get_instance_id())
	for id: int in _carried.duplicate():
		if not ids.has(id):
			_carried.erase(id)
			_victims.erase(id)
