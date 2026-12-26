class_name Bleeding
extends Node

## Two seconds of visual bleeding attached to whoever a trap just hurt. The player sees
## blood at the screen edges and enemies leave bloody boot prints. It never changes health,
## movement or AI, and removes itself when it is done.

const DURATION: float = 2.0
## The screen blood stays solid, then fades over this many seconds at the end.
const FADE: float = 1.0
## Metres walked between one boot print and the next.
const STRIDE: float = 0.7
## How far each foot lands from the middle of the path, in metres.
const FOOT_OFFSET: float = 0.16
## How far below the body's origin to look for floor. Enemy origins are at the waist.
const FLOOR_PROBE: float = 1.6
## Layer 1 is world geometry (ADR-0010), so prints never land on actors.
const WORLD_LAYER_MASK: int = 1
## Above the 3D view and below the HUD, which is a CanvasLayer on layer 1.
const OVERLAY_LAYER: int = 0

const SCREEN_BLOOD := preload("res://assets/textures/blood/screen_blood.png")
const SPLASH := preload("res://assets/textures/blood/blood_splash.tres")
const SpellImpact := preload("res://scenes/spells/spell_impact.gd")

var _victim: Node3D
var _remaining: float = DURATION
## The player's screen blood. Null for enemies.
var _overlay: TextureRect
var _last_position: Vector3
var _travelled: float = 0.0
var _left_foot: bool = true


## Shows blood for a hit that has just landed on `victim`. A hit while already bleeding
## restarts the two seconds. An enemy killed by the hit gets one splash instead.
static func start(victim: Node3D) -> void:
	var is_player: bool = victim.is_in_group("player")
	var health: Health = Health.of(victim)
	if not is_player and health != null and health.is_dead():
		SpellImpact.play(victim, SPLASH, victim.global_position)
		return
	var bleeding: Bleeding = of(victim)
	if bleeding != null:
		bleeding._refresh()
		return
	bleeding = Bleeding.new()
	bleeding.name = "Bleeding"
	bleeding._victim = victim
	bleeding._last_position = victim.global_position
	if is_player:
		bleeding._add_overlay()
	victim.add_child(bleeding)


## The bleeding in progress on `victim`, or null.
static func of(victim: Node3D) -> Bleeding:
	for child: Node in victim.get_children():
		if child is Bleeding and not child.is_queued_for_deletion():
			return child
	return null


func _physics_process(delta: float) -> void:
	if _overlay == null:
		_track_steps()
	advance(delta)


## Counts down, fades the screen blood, and ends the effect when time is up.
func advance(delta: float) -> void:
	_remaining -= delta
	if _overlay != null:
		_overlay.modulate.a = overlay_opacity()
	if _remaining <= 0.0:
		queue_free()


func overlay_opacity() -> float:
	return clampf(_remaining / FADE, 0.0, 1.0)


func _refresh() -> void:
	_remaining = DURATION
	advance(0.0)


func _add_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = OVERLAY_LAYER
	_overlay = TextureRect.new()
	_overlay.texture = SCREEN_BLOOD
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_overlay)
	add_child(layer)


## Leaves a print each time the victim has really moved a stride along the ground. Using the
## distance covered rather than velocity means pushing against a wall leaves nothing.
func _track_steps() -> void:
	var step: Vector3 = _victim.global_position - _last_position
	_last_position = _victim.global_position
	step.y = 0.0
	var body := _victim as CharacterBody3D
	if step.is_zero_approx() or (body != null and not body.is_on_floor()):
		return
	_travelled += step.length()
	if _travelled >= STRIDE:
		_travelled = fmod(_travelled, STRIDE)
		_leave_print(step.normalized())


func _leave_print(direction: Vector3) -> void:
	var side: float = -1.0 if _left_foot else 1.0
	var from: Vector3 = _victim.global_position + direction.cross(Vector3.UP) * FOOT_OFFSET * side
	var query := PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * FLOOR_PROBE, WORLD_LAYER_MASK)
	var hit: Dictionary = _victim.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	# A sibling of the victim, so the trail survives its death and unloads with the level.
	_victim.get_parent().add_child(
		BloodFootprint.create(hit["position"], hit["normal"], direction, _left_foot))
	_left_foot = not _left_foot
