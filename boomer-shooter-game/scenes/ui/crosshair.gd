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
var _interaction_prompts: Dictionary[Node, String] = {}
var _interaction_label: Label


func _ready() -> void:
	EventBus.active_spell_changed.connect(_on_active_spell_changed)
	_interaction_label = Label.new()
	_interaction_label.name = &"InteractionPrompt"
	_interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interaction_label.mouse_filter = MOUSE_FILTER_IGNORE
	_interaction_label.z_index = 1
	_interaction_label.add_theme_font_size_override("font_size", 12)
	_interaction_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_interaction_label.add_theme_constant_override("outline_size", 3)
	_interaction_label.hide()
	add_child(_interaction_label)
	_interaction_label.set_anchors_and_offsets_preset(PRESET_CENTER)
	_interaction_label.offset_left = -100.0
	_interaction_label.offset_right = 100.0
	_interaction_label.offset_top = ring_radius + ring_width + 5.0
	_interaction_label.offset_bottom = _interaction_label.offset_top + _interaction_label.get_minimum_size().y
	EventBus.interaction_prompt_changed.connect(_on_interaction_prompt_changed)


func _on_interaction_prompt_changed(source: Node, prompt: String) -> void:
	_interaction_prompts.erase(source)
	if not prompt.is_empty():
		_interaction_prompts[source] = prompt
	if _interaction_prompts.is_empty():
		_interaction_label.hide()
		return
	# Dictionaries preserve insertion order, so the newest prompt takes priority.
	_interaction_label.text = _interaction_prompts.values().back()
	_interaction_label.show()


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
