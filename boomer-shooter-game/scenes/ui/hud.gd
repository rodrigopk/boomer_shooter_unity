extends CanvasLayer

## HUD — shows player health (red, bottom-left) and the active spell's name, level and
## progress to the next level (ADR-0034). Seeds health from GameState to avoid
## init-ordering races, then listens to EventBus for live updates.

enum Pose { NEUTRAL, FLINCH, WINCE, GRIN, SMILE }

const DAMAGE_STAGES := 5

var _previous_hp: int = -1
var _reaction: Tween
var _active_spell: SpellData = null

@onready var _portrait: Sprite2D = $Control/Portrait
@onready var _health_label: Label = $Control/HealthLabel
@onready var _spell_icon: TextureRect = $Control/SpellIcon
@onready var _spell_name_label: Label = $Control/SpellNameLabel
@onready var _spell_level_label: Label = $Control/SpellLevelLabel
@onready var _spell_xp_bar: ProgressBar = $Control/SpellXpBar


func _ready() -> void:
	_portrait.vframes = DAMAGE_STAGES
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.active_spell_changed.connect(_on_spell_changed)
	EventBus.spell_progress_changed.connect(_on_spell_progress_changed)

	# Seed health from GameState so we paint correctly even if its signal already fired.
	_on_health_changed(GameState.current_health, GameState.max_health)


func _on_health_changed(current: int, max_hp: int) -> void:
	_update_readout(_health_label, current, max_hp)
	if max_hp <= 0:
		return
	# Rows track damage in 20% steps. Columns track expressions independently.
	var lost_hp := clampi(max_hp - current, 0, max_hp)
	var row := mini(floori(float(lost_hp) * DAMAGE_STAGES / max_hp), DAMAGE_STAGES - 1)
	_portrait.frame_coords = Vector2i(_portrait.frame_coords.x, row)
	if _previous_hp >= 0 and current != _previous_hp:
		_play_reaction(current < _previous_hp)
	_previous_hp = current


func _set_pose(pose: int) -> void:
	_portrait.frame_coords = Vector2i(pose, _portrait.frame_coords.y)


func _play_reaction(hurt: bool) -> void:
	if _reaction != null:
		_reaction.kill()
	var first: int = Pose.FLINCH if hurt else Pose.GRIN
	_set_pose(first)
	_reaction = create_tween()
	_reaction.tween_interval(0.07 if hurt else 0.09)
	_reaction.tween_callback(_set_pose.bind(first + 1))
	_reaction.tween_interval(0.27 if hurt else 0.5)
	_reaction.tween_callback(_set_pose.bind(Pose.NEUTRAL))


func _on_spell_progress_changed(spell: SpellData, level: int, fraction: float) -> void:
	# A bolt can land after switching away; its progress must not overwrite the display.
	if spell != _active_spell:
		return
	_spell_level_label.text = "Lv %d" % level
	_spell_xp_bar.value = fraction * _spell_xp_bar.max_value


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
	_active_spell = spell
	if spell == null:
		_spell_icon.texture = null
		_spell_name_label.text = ""
		return
	_spell_name_label.text = spell.display_name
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
