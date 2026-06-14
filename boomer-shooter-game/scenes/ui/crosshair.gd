extends Control

## Minimal aiming crosshair that doubles as a spell indicator: a white center
## dot for aiming, surrounded by a thin ring tinted with the active spell's
## color (see SpellData.color). The ring recolors on EventBus.active_spell_changed.
##
## Drawn with _draw() (pixel sizes) rather than textures so it inherits the retro
## look from project settings (ADR-0003) and stays data-driven (ADR-0004).

## Radius of the colored ring, in pixels (before viewport upscaling).
@export var ring_radius: float = 8.0
## Stroke width of the ring, in pixels.
@export var ring_width: float = 1.5
## Radius of the white center aiming dot, in pixels.
@export var dot_radius: float = 1.5

var _color: Color = Color.WHITE


func _ready() -> void:
	EventBus.active_spell_changed.connect(_on_active_spell_changed)


## The color the ring is currently drawn with. Exposed for tests/HUD.
func current_color() -> Color:
	return _color


func _on_active_spell_changed(spell: SpellData) -> void:
	# Ignore null (e.g. spell cleared) so the ring keeps its last meaningful color.
	if spell == null:
		return
	_color = spell.color
	queue_redraw()


func _draw() -> void:
	# size is the Control's rect; draw relative to its center.
	var center: Vector2 = size * 0.5
	draw_arc(center, ring_radius, 0.0, TAU, 32, _color, ring_width, true)
	draw_circle(center, dot_radius, Color.WHITE)
