extends ColorRect

## Shared title and pause pages, laid out in the game's 640 × 360 viewport.
signal start_requested
signal exit_requested

# DawnBringer 32, from assets/palettes/dawnbringer_32.gpl.
const INDIGO := Color("#222034")
const BRONZE := Color("#8a6f30")
const COPPER := Color("#d9a066")
const PARCHMENT := Color("#eec39a")
const RED := Color("#d95763")
const GOLD := Color("#fbf236")

const LEFT := {"W": "Forward", "S": "Back", "A": "Left", "D": "Right",
	"1": "Firebolt", "2": "Ice Cone", "3": "Lightning"}
const RIGHT := {"E": "Activate / Use", "Space": "Jump", "Left mouse": "Cast spell",
	"Esc": "Pause", "Mouse": "Look"}

var _options := Control.new()
var _map := Control.new()
var _controls: Button
var _first: Button


func _init(paused_menu: bool = false) -> void:
	color = INDIGO
	theme = preload("res://assets/ui/menu_theme.tres")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_options)
	add_child(_map)
	_map.hide()
	var title := "Paused" if paused_menu else "[boomer shooter game]"
	_label(_options, title, 0, 162, 60, COPPER)
	if not paused_menu:
		_first = _button("Start game", 213, start_requested.emit)
		var version := str(ProjectSettings.get_setting("application/config/version"))
		_label(_options, "v " + version.get_slice("-", 0), 0, 337, 24, COPPER)
	_controls = _button("Controls", 213 if paused_menu else 233, _show_controls)
	if paused_menu:
		_first = _controls
	_button("Exit to main" if paused_menu else "Exit", 233 if paused_menu else 253, exit_requested.emit)
	_label(_map, "Controls", 28, 50, 32, COPPER)
	_control_column(LEFT, 28, 36)
	_control_column(RIGHT, 328, 110)
	_control_row("Esc", "- Back", 0, 337, 0, COPPER)


func _control_column(bindings: Dictionary, x: int, key_width: int) -> void:
	var y := 96
	for key: String in bindings:
		_control_row(key, bindings[key], x, y, key_width)
		y += 33


func _control_row(key: String, description: String, x: int, y: int, key_width: int,
		ink: Color = PARCHMENT) -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(x, y - 16)
	row.size = Vector2(640 if x == 0 else 284, 32)
	row.add_theme_constant_override("separation", 10)
	if x == 0:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
	_map.add_child(row)

	var binding := Label.new()
	binding.text = "[%s]" % key
	binding.custom_minimum_size.x = key_width
	binding.add_theme_font_override("font", ThemeDB.fallback_font)
	binding.add_theme_font_size_override("font_size", 16)
	binding.add_theme_color_override("font_color", ink)
	row.add_child(binding)

	var action := Label.new()
	action.text = description
	action.add_theme_color_override("font_color", ink)
	row.add_child(action)


func _ready() -> void:
	visibility_changed.connect(_focus_first)
	_focus_first()


func _focus_first() -> void:
	if is_visible_in_tree():
		_first.grab_focus()


func _show_controls() -> void:
	_options.hide()
	_map.show()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and _map.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_map.hide()
		_options.show()
		_controls.grab_focus()


func _label(page: Control, caption: String, x: int, y: int, font_size: int, ink: Color = PARCHMENT) -> void:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	page.add_child(label)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(x, y - font_size)
	label.size = Vector2(640 if x == 0 else 300, font_size * 2)
	if x == 0:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _button(caption: String, y: int, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	# Trim font padding so adjacent 20-pixel button rows never overlap.
	var font := FontVariation.new()
	font.base_font = theme.default_font
	font.spacing_top = -3
	font.spacing_bottom = -3
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 24)
	# Keep native button text for keyboard navigation and accessibility.
	# Draw the caption in two inks, preserving the font's normal spacing.
	for state: String in ["font", "font_hover", "font_focus", "font_pressed", "font_hover_pressed"]:
		button.add_theme_color_override(state + "_color", Color.TRANSPARENT)
	button.draw.connect(_draw_option.bind(button))
	for state: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	_options.add_child(button)
	button.size = Vector2(160, 20)
	button.position = Vector2(roundf((640 - button.size.x) / 2), roundf(y - button.size.y / 2))
	return button


func _draw_option(button: Button) -> void:
	var font := button.get_theme_font("font")
	var size_px := button.get_theme_font_size("font_size")
	var caption := button.text
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var start := Vector2(roundf((button.size.x - width) / 2),
		roundf((button.size.y - font.get_height(size_px)) / 2 + font.get_ascent(size_px)))
	var focused := button.has_focus()
	button.draw_string(font, start, caption.left(1), HORIZONTAL_ALIGNMENT_LEFT, -1, size_px,
		GOLD if focused else RED)
	start.x += font.get_string_size(caption.left(1), HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	button.draw_string(font, start, caption.substr(1), HORIZONTAL_ALIGNMENT_LEFT, -1, size_px,
		Color.WHITE if focused else PARCHMENT)
	if focused:
		for side: int in [-1, 1]:
			_diamond(button, (button.size / 2 + Vector2(side * (width / 2 + 10), 0)).round(), GOLD)


func _draw() -> void:
	draw_rect(Rect2(8, 8, 624, 344), BRONZE, false, 1)
	for x: int in [8, 632]:
		for y: int in [8, 352]:
			_diamond(self, Vector2(x, y), COPPER)


func _diamond(surface: CanvasItem, center: Vector2, ink: Color) -> void:
	for y in range(-3, 4):
		var radius := 3 - absi(y)
		surface.draw_rect(Rect2(center + Vector2(-radius, y), Vector2(radius * 2 + 1, 1)), ink)
