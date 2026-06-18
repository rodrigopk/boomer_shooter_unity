extends Control

## First-person wand viewmodel — a procedural 2D weapon pinned to the bottom-center
## of the HUD CanvasLayer (see ADR-0022). Mirrors the crosshair's approach: drawn with
## _draw() and recolored to the active spell, so it inherits the retro look (ADR-0003)
## and stays a drop-in for a future PNG sprite. On top of that it adds motion — a
## gentle walk-bob driven by the player's speed, and a recoil + muzzle-flash kick on
## each cast.
##
## Motion is transform-only: walk-bob and recoil move `position`, which the renderer
## applies for free. _draw() re-runs only when the drawn pixels actually change — on a
## spell recolor and during the brief cast flash — never per movement frame.

## The player whose velocity drives the walk-bob. Editor-wired (ADR-0019). Reading
## continuous velocity each frame is a deliberate direct read, not an EventBus signal:
## per-frame state doesn't belong on the discrete-event bus (ADR-0002).
@export var player_body: CharacterBody3D

## Wand geometry, in pixels (pre-upscale), tuned against the 640×360 viewport.
@export var shaft_length: float = 64.0
@export var shaft_width: float = 8.0
@export var tip_radius: float = 9.0

## Walk-bob: peak sway in pixels and cycles/second at full speed. Amplitude scales
## with the player's planar speed, so standing still leaves the wand still.
@export var bob_amplitude: float = 5.0
@export var bob_frequency: float = 6.0
## Player planar speed (units/s) treated as "full speed" for bob scaling. Match the
## player's move_speed. Kept local so we only read `velocity` off the player.
@export var reference_speed: float = 5.0

## Cast feedback: downward kick distance (pixels) and how long recoil + flash settle.
@export var recoil_distance: float = 14.0
@export var cast_feedback_time: float = 0.18

var _color: Color = Color.WHITE
var _bob_time: float = 0.0
var _rest_position: Vector2 = Vector2.ZERO
var _recoil: float = 0.0  # current downward recoil offset in pixels (0 at rest)
var _flash: float = 0.0   # 0..1 muzzle-flash intensity at the tip
var _tween: Tween


func _ready() -> void:
	_rest_position = position
	EventBus.active_spell_changed.connect(_on_active_spell_changed)
	EventBus.spell_cast.connect(_on_spell_cast)


## The color the wand glow is currently drawn with. Exposed for tests (parity with
## the crosshair's current_color()).
func current_color() -> Color:
	return _color


func _on_active_spell_changed(spell: SpellData) -> void:
	# Ignore null (e.g. spell cleared) so the wand keeps its last meaningful color.
	if spell == null:
		return
	_color = spell.color
	queue_redraw()


func _on_spell_cast(_spell: SpellData) -> void:
	# Kick the wand down and flash the tip, then settle back to rest.
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_recoil = recoil_distance
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "_recoil", 0.0, cast_feedback_time)
	# Flash fades via a method tween so the tip redraws while it decays.
	_tween.tween_method(_set_flash, 1.0, 0.0, cast_feedback_time)


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _process(delta: float) -> void:
	# Transform-only: advance the bob clock and reposition. No queue_redraw() here.
	_bob_time += delta * bob_frequency
	var offset: Vector2 = bob_offset(_bob_time, _planar_speed(), bob_amplitude)
	offset.y += _recoil
	position = _rest_position + offset


## Player's horizontal speed normalized to [0, 1] of reference_speed, so bob amplitude
## tracks how fast we're actually moving. Returns 0 when no player is wired.
func _planar_speed() -> float:
	if player_body == null or reference_speed <= 0.0:
		return 0.0
	var v: Vector3 = player_body.velocity
	var planar: float = Vector2(v.x, v.z).length()
	return clampf(planar / reference_speed, 0.0, 1.0)


## Pure walk-bob offset: a sideways sway with a smaller vertical bounce, scaled by
## normalized speed. At speed 0 the offset is exactly zero (the wand is still).
## Static so it can be unit-tested without a node.
static func bob_offset(time: float, speed: float, amplitude: float) -> Vector2:
	if speed <= 0.0:
		return Vector2.ZERO
	var x: float = sin(time) * amplitude * speed
	var y: float = absf(cos(time)) * amplitude * 0.5 * speed
	return Vector2(x, y)


func _draw() -> void:
	# Anchor the wand to the bottom-center of this Control's rect.
	var base: Vector2 = Vector2(size.x * 0.5, size.y)
	var tip: Vector2 = base - Vector2(0.0, shaft_length)

	# Shaft (handle): a dark bar from the bottom up to the tip.
	var half_w: float = shaft_width * 0.5
	draw_rect(Rect2(base.x - half_w, tip.y, shaft_width, shaft_length), Color(0.18, 0.14, 0.10))

	# Glowing tip in the active spell's color.
	draw_circle(tip, tip_radius, _color)

	# Muzzle flash: a bloom over the tip while flashing, fading with _flash.
	if _flash > 0.0:
		var flash_color := Color(_color.r, _color.g, _color.b, _flash)
		draw_circle(tip, tip_radius + tip_radius * 2.0 * _flash, flash_color)
