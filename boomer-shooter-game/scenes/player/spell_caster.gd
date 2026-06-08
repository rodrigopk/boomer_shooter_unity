class_name SpellCaster
extends Node3D

## Ordered list of spells the player carries. Assign in the editor.
@export var spells: Array[SpellData] = []

## The node whose global_position is used as the spawn point and whose
## -basis.z is the forward direction. Assign the player's Camera3D in the editor.
@export var muzzle: Node3D

var _active_index: int = 0
var _cooldown_remaining: float = 0.0


func _process(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining -= delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("select_spell_1"):
		select_spell(0)
	elif event.is_action_pressed("select_spell_2"):
		select_spell(1)
	elif event.is_action_pressed("cast_spell") and _cooldown_remaining <= 0.0:
		try_cast()


func active_spell() -> SpellData:
	if spells.is_empty():
		return null
	return spells[_active_index]


func select_spell(index: int) -> void:
	if index < 0 or index >= spells.size():
		Log.write("[SpellCaster] select_spell(%d) out of range — ignored" % index)
		return
	_active_index = index
	EventBus.active_spell_changed.emit(spells[_active_index])
	Log.write("[SpellCaster] Active spell: %s" % spells[_active_index].display_name)


## Attempts to cast the active spell. Returns false if mana insufficient or no spell set.
func try_cast() -> bool:
	var spell: SpellData = active_spell()
	if spell == null:
		Log.write("[SpellCaster] No spell assigned — cannot cast")
		return false
	if not GameState.try_spend_mana(spell.mana_cost):
		Log.write("[SpellCaster] Not enough mana to cast %s" % spell.display_name)
		return false
	_do_cast(spell)
	return true


func _do_cast(spell: SpellData) -> void:
	if muzzle == null:
		Log.write("[SpellCaster] No muzzle assigned — cannot cast")
		return
	if spell.projectile_scene == null:
		Log.write("[SpellCaster] No projectile scene on %s" % spell.display_name)
		return

	var projectile: Projectile = spell.projectile_scene.instantiate() as Projectile
	if projectile == null:
		Log.write("[SpellCaster] Failed to instantiate projectile scene")
		return

	get_tree().root.add_child(projectile)
	projectile.global_position = muzzle.global_position
	var forward: Vector3 = -muzzle.global_basis.z
	projectile.launch(forward, spell.projectile_speed, spell.damage)

	_cooldown_remaining = spell.cooldown
	Log.write("[SpellCaster] Cast %s" % spell.display_name)
