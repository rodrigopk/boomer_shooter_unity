class_name SpellCaster
extends Node3D

## Fires the player's active spell (ADR-0034). The SpellBook owns which spell that is and
## how accurate it has become, and passes both in via set_progress().
##
## PROJECTILE spells fire once per press. CONE spells are a held beam that damages
## everything inside it on each tick. One recovery timer covers every spell and cone ticks,
## so neither tapping nor switching spells can beat the fire rate.

## The node whose global_position is the spawn point and whose -basis.z is the forward
## direction. Assign the player's Camera3D in the editor.
@export var muzzle: Node3D

const WeaponView = preload("res://scenes/ui/weapon_view.gd")

## Cone framing for first-person readability. A cone pointing straight down
## the view axis is seen end-on and reads as a disc; spraying it from a lowered "wand
## muzzle" point and tilting it down presents its triangular side to the camera, fanning
## out across the floor ahead (like the Cone-of-Cold reference).
const CONE_PITCH_DOWN: float = deg_to_rad(18.0)  # downward tilt of the spray
const CONE_ORIGIN_DROP: float = 0.45             # spawn this far below the eye
const CONE_ORIGIN_FORWARD: float = 0.3           # and this far ahead (out of the face)
const CONE_ORIGIN_RIGHT: float = 0.32            # fallback when no wand HUD is present
const WAND_TIP_DEPTH: float = 0.8               # distance in front of the camera

var _progress: SpellProgress = null
# Seconds until any spell may fire or tick again. Goes slightly negative on the frame it
# runs out; keeping that remainder holds the cone's tick rate steady at any frame rate.
var _recovery: float = 0.0

# Active held cone beam (CONE cast_type), or null when not firing a cone.
var _cone: ConeArea = null
# Low-level cones swing from one random yaw to the next between ticks (radians).
var _sway_from: float = 0.0
var _sway_to: float = 0.0


func _ready() -> void:
	# Read the wand's screen position after its walk-bob and recoil update.
	process_priority = 1


func _process(delta: float) -> void:
	advance(delta, Input.is_action_pressed("cast_spell"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cast_spell"):
		press_fire()


## Sets the active spell (called by the SpellBook) and stops any cone in progress.
## Recovery carries over, so switching is never a faster way to fire.
func set_progress(progress: SpellProgress) -> void:
	_progress = progress
	_stop_cone()


func active_progress() -> SpellProgress:
	return _progress


## Fires a bolt, the moment the button goes down. Cones are driven by advance() instead.
func press_fire() -> void:
	if _progress == null or _is_cone() or _recovery > 0.0:
		return
	_fire_projectile()


## Runs recovery and the held cone for one frame. `firing` is whether the fire button is
## held. Separate from Input polling so it is testable.
func advance(delta: float, firing: bool) -> void:
	if _recovery > 0.0:
		_recovery -= delta
	if not firing or not _is_cone():
		_stop_cone()
		return
	if _cone == null:
		_start_cone()
	if _cone == null:
		return
	_cone.aim(_cone_origin(), _cone_direction())
	if _recovery <= 0.0:
		_cone.apply_damage_tick()
		_recovery += _progress.spell.cone_tick_interval
		_sway_from = _sway_to
		_sway_to = _random_drift()


func _is_cone() -> bool:
	return _progress != null and _progress.spell.cast_type == SpellData.CastType.CONE


func _random_drift() -> float:
	var drift: float = _progress.drift()
	return randf_range(-drift, drift)


func _fire_projectile() -> void:
	if muzzle == null:
		Log.warn("SpellCaster", "No muzzle assigned — cannot cast")
		return
	var spell: SpellData = _progress.spell
	var forward: Vector3 = _aimed_forward(_random_drift(), _random_drift())
	var projectile: Projectile = Projectile.spawn(
		spell.projectile_scene, muzzle.global_position, forward,
		spell.projectile_speed, spell.damage, spell.color, _source_actor(),
		-1, -1, spell.enemy_death_frames, spell.projectile_impact_frames, spell)
	if projectile == null:
		Log.warn("SpellCaster", "Could not spawn projectile for %s" % spell.display_name)
		return
	_recovery = spell.cooldown
	EventBus.spell_cast.emit(spell)
	Log.info("SpellCaster", "Cast %s (level %d)" % [spell.display_name, _progress.level()])


func _start_cone() -> void:
	if muzzle == null:
		return
	var spell: SpellData = _progress.spell
	_sway_from = _random_drift()
	_sway_to = _sway_from
	_cone = ConeArea.spawn(
		_cone_origin(), _cone_direction(),
		spell.cone_range, spell.cone_angle_deg, spell.damage,
		spell.color, 0.0, ConeArea.PLAYER_LAYER, ConeArea.PLAYER_MASK,
		spell.cone_tick_interval, _source_actor(), spell.enemy_death_frames,
		spell.cone_impact_frames, spell)
	EventBus.spell_cast.emit(spell)
	Log.info("SpellCaster", "Cone beam started: %s" % spell.display_name)


func _stop_cone() -> void:
	if _cone != null and is_instance_valid(_cone):
		_cone.queue_free()
	_cone = null


## The actor that owns this caster — the Player — used as the damage source so
## enemies aggro the player who shot them (ADR-0024). The caster lives under the
## Player, which is the sole member of the "player" group.
func _source_actor() -> Node:
	return get_tree().get_first_node_in_group("player")


## Muzzle forward (-basis.z), rotated by yaw (around up) then pitch (around right).
## When muzzle is null, falls back to the node's own forward so logic tests still run.
func _aimed_forward(yaw: float, pitch: float) -> Vector3:
	var base: Vector3 = -muzzle.global_basis.z if muzzle != null else -global_basis.z
	return drift_direction(base, yaw, pitch)


## The wand is a flat HUD sprite. Project its animated tip into the 3D world
## so the damage volume and frost spray start at the same screen pixel.
func _cone_origin() -> Vector3:
	var camera: Camera3D = muzzle as Camera3D
	if camera != null:
		for node: Node in get_tree().get_nodes_in_group("wand_viewmodel"):
			var wand_view: WeaponView = node as WeaponView
			if wand_view.player_body != get_parent() or not wand_view.is_visible_in_tree():
				continue
			var tip: Vector2 = wand_view.get_global_transform_with_canvas() * wand_view.tip_position()
			return camera.project_position(tip, WAND_TIP_DEPTH)
	var eye: Vector3 = muzzle.global_position if muzzle != null else global_position
	var view: Basis = muzzle.global_basis if muzzle != null else global_basis
	return eye + Vector3.DOWN * CONE_ORIGIN_DROP - view.z * CONE_ORIGIN_FORWARD \
		+ view.x * CONE_ORIGIN_RIGHT


## Spray direction: the aim, tilted down so the cone fans out along the floor ahead, plus
## the sway. The swing reaches its next angle exactly when the next damage tick lands.
func _cone_direction() -> Vector3:
	var swing: float = clampf(1.0 - _recovery / _progress.spell.cone_tick_interval, 0.0, 1.0)
	return _aimed_forward(lerpf(_sway_from, _sway_to, swing), -CONE_PITCH_DOWN)


## Rotates `forward` by `yaw` around world up and `pitch` around its right axis. Pure —
## unit-testable. Zero yaw/pitch returns the input unchanged.
static func drift_direction(forward: Vector3, yaw: float, pitch: float) -> Vector3:
	var f: Vector3 = forward.normalized()
	if yaw == 0.0 and pitch == 0.0:
		return f
	f = f.rotated(Vector3.UP, yaw)
	var right: Vector3 = f.cross(Vector3.UP)
	if right.length() < 0.001:
		right = Vector3.RIGHT
	f = f.rotated(right.normalized(), pitch)
	return f.normalized()
