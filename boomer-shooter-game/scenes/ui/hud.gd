extends CanvasLayer

## HUD — shows player health, mana, and active spell icon.
## Seeds initial values from GameState to avoid init-ordering races,
## then listens to EventBus signals for live updates.

@onready var _health_bar: ProgressBar = $Control/HealthBar
@onready var _health_label: Label = $Control/HealthLabel
@onready var _mana_bar: ProgressBar = $Control/ManaBar
@onready var _mana_label: Label = $Control/ManaLabel
@onready var _spell_icon: TextureRect = $Control/SpellIcon


func _ready() -> void:
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.player_mana_changed.connect(_on_mana_changed)
	EventBus.active_spell_changed.connect(_on_spell_changed)

	# Seed from GameState so we paint correctly even if signals already fired.
	_on_health_changed(GameState.current_health, GameState.max_health)
	_on_mana_changed(GameState.current_mana, GameState.max_mana)


func _on_health_changed(current: int, max_hp: int) -> void:
	if max_hp <= 0:
		return
	_health_bar.max_value = max_hp
	_health_bar.value = current
	_health_label.text = "%d / %d" % [current, max_hp]


func _on_mana_changed(current: int, max_mana: int) -> void:
	if max_mana <= 0:
		return
	_mana_bar.max_value = max_mana
	_mana_bar.value = current
	_mana_label.text = "%d / %d" % [current, max_mana]


func _on_spell_changed(spell: SpellData) -> void:
	if spell == null:
		_spell_icon.texture = null
		return
	_spell_icon.texture = spell.icon
