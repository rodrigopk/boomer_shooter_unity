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
	_update_bar(_health_bar, _health_label, current, max_hp)


func _on_mana_changed(current: int, max_mana: int) -> void:
	_update_bar(_mana_bar, _mana_label, current, max_mana)


## Paints a bar + its "current / max" label. Ignores non-positive maxima
## (an uninitialized resource) to avoid a divide-by-zero-looking empty bar.
func _update_bar(bar: ProgressBar, label: Label, current: int, maximum: int) -> void:
	if maximum <= 0:
		return
	bar.max_value = maximum
	bar.value = current
	label.text = "%d / %d" % [current, maximum]


func _on_spell_changed(spell: SpellData) -> void:
	if spell == null:
		_spell_icon.texture = null
		return
	_spell_icon.texture = icon_for(spell)


## Resolves the texture to show for a spell: its assigned icon if any, otherwise a
## solid swatch in the spell's color so the indicator is visible without art
## (the same color the crosshair ring uses).
static func icon_for(spell: SpellData) -> Texture2D:
	if spell.icon != null:
		return spell.icon
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(spell.color)
	return ImageTexture.create_from_image(img)
