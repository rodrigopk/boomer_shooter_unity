class_name SpellBook
extends Node

## The player's spells and how well they know each one (ADR-0034). Handles switching with
## the number keys, awards experience for damage dealt, and hands the active spell to the
## SpellCaster. Progress lives here, so it resets with the player on every run.

## Spells in key order: the first is on 1, and is active at the start.
@export var spells: Array[SpellData] = []
## The player's SpellCaster, given the active spell. Assign in the editor.
@export var caster: SpellCaster

const SELECT_ACTION: String = "select_spell_%d"
const KILL_XP_MULTIPLIER: int = 2

var _progress: Array[SpellProgress] = []
var _active: int = -1


func _ready() -> void:
	for spell: SpellData in spells:
		_progress.append(SpellProgress.make(spell))
	EventBus.spell_damage_dealt.connect(_on_spell_damage_dealt)
	# Deferred so the HUD is listening before the first spell is announced.
	select.call_deferred(0)


func _unhandled_input(event: InputEvent) -> void:
	for i: int in range(spells.size()):
		if event.is_action_pressed(SELECT_ACTION % (i + 1)):
			select(i)


## Makes the spell in slot `index` active. Ignores empty slots and the current spell.
func select(index: int) -> void:
	if index == _active or index < 0 or index >= _progress.size():
		return
	_active = index
	if caster != null:
		caster.set_progress(active())
	EventBus.active_spell_changed.emit(active().spell)
	_announce(active())


## The active spell and its progress, or null before the first selection.
func active() -> SpellProgress:
	return _progress[_active] if _active >= 0 else null


## Which slot is active, or -1 before the first selection.
func active_index() -> int:
	return _active


func _on_spell_damage_dealt(spell: SpellData, source: Node, amount: int, lethal: bool) -> void:
	# Enemies cast the same spells, so only the player's own hits count.
	if source == null or source != get_parent():
		return
	for progress: SpellProgress in _progress:
		if progress.spell != spell:
			continue
		var leveled_up: bool = progress.add_xp(amount * KILL_XP_MULTIPLIER if lethal else amount)
		_announce(progress)
		if leveled_up:
			EventBus.spell_leveled_up.emit(spell, progress.level())
		return


func _announce(progress: SpellProgress) -> void:
	EventBus.spell_progress_changed.emit(progress.spell, progress.level(), progress.level_fraction())
