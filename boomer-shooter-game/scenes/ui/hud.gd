extends CanvasLayer

## HUD — shows player health (red, bottom-left), the held wand's name + quality and its
## remaining charges, and a bag draw-cooldown progress bar (ADR-0023). Seeds health from
## GameState to avoid init-ordering races, then listens to EventBus for live updates.
## Mana was removed in ADR-0023; charges on the wand replace it.

enum Pose { NEUTRAL, FLINCH, WINCE, GRIN, SMILE }

const DAMAGE_STAGES := 5

var _previous_hp: int = -1
var _reaction: Tween

@onready var _portrait: Sprite2D = $Control/Portrait
@onready var _health_label: Label = $Control/HealthLabel
@onready var _spell_icon: TextureRect = $Control/SpellIcon
## New wand-model widgets. Resolved leniently so the script is safe before the editor
## adds them (and so the pure helpers stay unit-testable without the scene).
@onready var _wand_name_label: Label = get_node_or_null("Control/WandNameLabel")
@onready var _charges_label: Label = get_node_or_null("Control/ChargesLabel")
@onready var _bag_cooldown_bar: ProgressBar = get_node_or_null("Control/BagCooldownBar")


func _ready() -> void:
	_portrait.vframes = DAMAGE_STAGES
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.active_spell_changed.connect(_on_spell_changed)
	EventBus.held_wand_changed.connect(_on_held_wand_changed)
	EventBus.wand_charges_changed.connect(_on_charges_changed)
	EventBus.bag_cooldown_changed.connect(_on_bag_cooldown_changed)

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


func _on_held_wand_changed(wand: Wand) -> void:
	if _wand_name_label != null:
		_wand_name_label.text = wand.display_name() if wand != null else "—"
	_set_charges(wand.charges if wand != null else 0)


func _on_charges_changed(charges: int) -> void:
	_set_charges(charges)


func _on_bag_cooldown_changed(remaining: float, total: float) -> void:
	if _bag_cooldown_bar != null:
		# Bar fills as the cooldown elapses; a full bar means the bag is ready to draw.
		_bag_cooldown_bar.value = cooldown_fraction(remaining, total) * 100.0


func _set_charges(charges: int) -> void:
	if _charges_label != null:
		_charges_label.text = format_charges(charges)


## Paints a "current/max" number on a label. Ignores non-positive maxima
## (an uninitialized resource) to avoid showing a divide-looking "0/0".
func _update_readout(label: Label, current: int, maximum: int) -> void:
	if maximum <= 0:
		return
	label.text = format_readout(current, maximum)


## The string shown for a stat. Pure and unit-testable.
static func format_readout(current: int, maximum: int) -> String:
	return "%d/%d" % [current, maximum]


## The charge count shown beside the wand. Clamped at zero. Pure and unit-testable.
static func format_charges(charges: int) -> String:
	return "%d" % maxi(0, charges)


## Fraction in [0, 1] of the draw cooldown that has elapsed: 1.0 = ready (full bar),
## 0.0 = just drew. A non-positive total reads as ready. Pure and unit-testable.
static func cooldown_fraction(remaining: float, total: float) -> float:
	if total <= 0.0:
		return 1.0
	return clampf((total - remaining) / total, 0.0, 1.0)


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
