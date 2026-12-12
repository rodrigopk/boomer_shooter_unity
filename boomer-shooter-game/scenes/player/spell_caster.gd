class_name SpellCaster
extends Node3D

## Fires the player's currently held wand (ADR-0023). The wand — a spell + quality +
## charges — is owned by the BagOfHolding and pushed in via set_wand(). This component
## knows nothing about drawing, dropping, or cooldowns; it only turns "fire" into a
## projectile or a cone beam and spends the wand's charges.
##
## PROJECTILE spells are discrete, gated by the spell's `cooldown` (rate of fire).
## CONE spells are a held beam: while fire is held, one charge is consumed every
## `cone_tick_interval` (0.5s) and the cone damages everything inside (ConeArea).
## Firing a spent wand does nothing but emit `spell_fizzled` (viewmodel wiggle + smoke).

## The node whose global_position is the spawn point and whose -basis.z is the forward
## direction. Assign the player's Camera3D in the editor.
@export var muzzle: Node3D

const WeaponView = preload("res://scenes/ui/weapon_view.gd")

## Cone framing for first-person readability (ADR-0023). A cone pointing straight down
## the view axis is seen end-on and reads as a disc; spraying it from a lowered "wand
## muzzle" point and tilting it down presents its triangular side to the camera, fanning
## out across the floor ahead (like the Cone-of-Cold reference).
const CONE_PITCH_DOWN: float = deg_to_rad(18.0)  # downward tilt of the spray
const CONE_ORIGIN_DROP: float = 0.45             # spawn this far below the eye
const CONE_ORIGIN_FORWARD: float = 0.3           # and this far ahead (out of the face)
const CONE_ORIGIN_RIGHT: float = 0.32            # fallback when no wand HUD is present
const WAND_TIP_DEPTH: float = 0.8               # distance in front of the camera

var _wand: Wand = null
var _cooldown_remaining: float = 0.0

# Active held cone beam (CONE cast_type), or null when not firing a cone.
var _cone: ConeArea = null
var _cone_tick_accum: float = 0.0
# Aim drift (radians) applied for the duration of one cone beam — fixed at beam start
# so the beam doesn't jitter (Defective wands only; 0 otherwise).
var _cone_yaw: float = 0.0
var _cone_pitch: float = 0.0


func _ready() -> void:
	# Read the wand's screen position after its walk-bob and recoil update.
	process_priority = 1


func _process(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining -= delta
	if _is_cone_wand():
		drive_cone(delta, Input.is_action_pressed("cast_spell"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cast_spell"):
		press_fire()


## Sets the active wand (called by the BagOfHolding). Stops any in-flight cone beam and
## announces the spell so the crosshair / viewmodel recolor. A null wand leaves the
## caster idle.
func set_wand(wand: Wand) -> void:
	_wand = wand
	_stop_cone()
	if _wand != null and _wand.spell != null:
		EventBus.active_spell_changed.emit(_wand.spell)


func active_wand() -> Wand:
	return _wand


## Discrete fire (the moment the button goes down). Projectiles fire here; cone beams
## are driven by drive_cone() while held. A spent wand fizzles for either type.
func press_fire() -> void:
	if _wand == null or _wand.spell == null:
		return
	if _wand.is_spent():
		EventBus.spell_fizzled.emit()
		Log.info("SpellCaster", "Spent wand — fizzle")
		return
	if _wand.spell.cast_type == SpellData.CastType.CONE:
		return  # handled by drive_cone() while the button is held
	if _cooldown_remaining > 0.0:
		return
	_fire_projectile()


## Maintains the held cone beam. Called every frame for a cone wand with whether the
## fire button is currently held. Starts the beam on first hold (and ticks once), keeps
## it aimed at the muzzle, consumes one charge per `cone_tick_interval`, and stops on
## release or when the wand runs dry. Separated from Input polling so it is testable.
func drive_cone(delta: float, firing: bool) -> void:
	if not firing or _wand == null or _wand.is_spent():
		_stop_cone()
		return
	if _cone == null:
		_start_cone()
		_cone_tick_accum = 0.0
		_consume_cone_tick()  # the initial hold spends one charge immediately
		return
	_cone.aim(_cone_origin(), _cone_direction())
	_cone_tick_accum += delta
	if _cone_tick_accum >= _wand.spell.cone_tick_interval:
		_cone_tick_accum -= _wand.spell.cone_tick_interval
		_consume_cone_tick()


func _is_cone_wand() -> bool:
	return _wand != null and _wand.spell != null \
		and _wand.spell.cast_type == SpellData.CastType.CONE


func _fire_projectile() -> void:
	if muzzle == null:
		Log.warn("SpellCaster", "No muzzle assigned — cannot cast")
		return
	var spell: SpellData = _wand.spell
	var drift: float = _wand.accuracy_drift()
	var forward: Vector3 = _aimed_forward(
		randf_range(-drift, drift), randf_range(-drift, drift))
	var projectile: Projectile = Projectile.spawn(
		spell.projectile_scene, muzzle.global_position, forward,
		spell.projectile_speed, _wand.effective_damage(), spell.color, _source_actor(),
		-1, -1, spell.enemy_death_frames, spell.projectile_impact_frames, spell)
	if projectile == null:
		Log.warn("SpellCaster", "Could not spawn projectile for %s" % spell.display_name)
		return
	_cooldown_remaining = spell.cooldown
	_wand.charges -= 1
	EventBus.spell_cast.emit(spell)
	EventBus.wand_charges_changed.emit(_wand.charges)
	Log.info("SpellCaster", "Cast %s (%d charges left)" % [spell.display_name, _wand.charges])


func _start_cone() -> void:
	if muzzle == null:
		return
	var spell: SpellData = _wand.spell
	var drift: float = _wand.accuracy_drift()
	_cone_yaw = randf_range(-drift, drift)
	_cone_pitch = randf_range(-drift, drift)
	_cone = ConeArea.spawn(
		_cone_origin(), _cone_direction(),
		spell.cone_range, spell.cone_angle_deg, _wand.effective_damage(),
		spell.color, 0.0, ConeArea.PLAYER_LAYER, ConeArea.PLAYER_MASK,
		spell.cone_tick_interval, _source_actor(), spell.enemy_death_frames,
		spell.cone_impact_frames)
	EventBus.spell_cast.emit(spell)
	Log.info("SpellCaster", "Cone beam started: %s" % spell.display_name)


func _consume_cone_tick() -> void:
	if _wand == null or _wand.is_spent():
		_stop_cone()
		return
	_wand.charges -= 1
	if _cone != null:
		_cone.apply_damage_tick()
	EventBus.wand_charges_changed.emit(_wand.charges)
	if _wand.is_spent():
		_stop_cone()


func _stop_cone() -> void:
	if _cone != null and is_instance_valid(_cone):
		_cone.queue_free()
	_cone = null
	_cone_tick_accum = 0.0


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


## Spray direction: the aim, pitched downward (a negative pitch tilts down) plus the
## beam's fixed drift, so the cone fans out and toward the floor ahead.
func _cone_direction() -> Vector3:
	return _aimed_forward(_cone_yaw, _cone_pitch - CONE_PITCH_DOWN)


## Rotates `forward` by `yaw` around world up and `pitch` around its right axis. Pure —
## unit-testable. Zero yaw/pitch returns the input unchanged (Regular/Superior wands).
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
