extends CanvasLayer

## HUD — shows player health and mana as numbers (Hexen-style: red HP bottom-left,
## blue MP bottom-right) plus the active spell icon. Seeds initial values from
## GameState to avoid init-ordering races, then listens to EventBus for live updates.

@onready var _health_label: Label = $Control/HealthLabel
@onready var _mana_label: Label = $Control/ManaLabel
@onready var _spell_icon: TextureRect = $Control/SpellIcon
## Optional small swatch beside the mana number, recolored to the active spell for
## identity. Present only if the scene defines it; missing is fine.
@onready var _mana_glyph: TextureRect = get_node_or_null("Control/ManaGlyph")


func _ready() -> void:
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.player_mana_changed.connect(_on_mana_changed)
	EventBus.active_spell_changed.connect(_on_spell_changed)

	# Seed from GameState so we paint correctly even if signals already fired.
	_on_health_changed(GameState.current_health, GameState.max_health)
	_on_mana_changed(GameState.current_mana, GameState.max_mana)


func _on_health_changed(current: int, max_hp: int) -> void:
	_update_readout(_health_label, current, max_hp)


func _on_mana_changed(current: int, max_mana: int) -> void:
	_update_readout(_mana_label, current, max_mana)


## Paints a "current/max" number on a label. Ignores non-positive maxima
## (an uninitialized resource) to avoid showing a divide-looking "0/0".
func _update_readout(label: Label, current: int, maximum: int) -> void:
	if maximum <= 0:
		return
	label.text = format_readout(current, maximum)


## The string shown for a stat. Pure and unit-testable.
static func format_readout(current: int, maximum: int) -> String:
	return "%d/%d" % [current, maximum]


func _on_spell_changed(spell: SpellData) -> void:
	if spell == null:
		_spell_icon.texture = null
		if _mana_glyph != null:
			_mana_glyph.texture = null
		return
	var tex: Texture2D = icon_for(spell)
	_spell_icon.texture = tex
	if _mana_glyph != null:
		_mana_glyph.texture = tex


## Resolves the texture to show for a spell: its assigned icon if any, otherwise a
## solid swatch in the spell's color so the indicator is visible without art
## (the same color the crosshair ring uses).
static func icon_for(spell: SpellData) -> Texture2D:
	if spell.icon != null:
		return spell.icon
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(spell.color)
	return ImageTexture.create_from_image(img)
