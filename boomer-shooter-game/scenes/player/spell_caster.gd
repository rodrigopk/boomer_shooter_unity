class_name SpellCaster
extends Node3D

## Spell to cast. Assign firebolt.tres in the editor.
@export var spell: SpellData

## The node whose global_position is used as the spawn point and whose
## -basis.z is the forward direction. Assign the player's Camera3D in the editor.
@export var muzzle: Node3D

var _cooldown_remaining: float = 0.0

func _process(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining -= delta

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cast_spell") and _cooldown_remaining <= 0.0:
		_cast()

func _cast() -> void:
	if spell == null:
		Log.write("[SpellCaster] No spell assigned — cannot cast")
		return
	if muzzle == null:
		Log.write("[SpellCaster] No muzzle assigned — cannot cast")
		return

	# Instantiate the projectile and add it to the root scene, not as a child of the player.
	var projectile: Projectile = spell.projectile_scene.instantiate() as Projectile
	if projectile == null:
		Log.write("[SpellCaster] Failed to instantiate projectile scene")
		return

	# Add to scene root so it doesn't move with the player.
	get_tree().root.add_child(projectile)

	# Position at muzzle and fire in muzzle's forward direction (-Z).
	projectile.global_position = muzzle.global_position
	var forward: Vector3 = -muzzle.global_basis.z
	projectile.launch(forward, spell.projectile_speed, spell.damage)

	_cooldown_remaining = spell.cooldown
	Log.write("[SpellCaster] Cast %s" % spell.display_name)
