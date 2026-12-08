extends Control

## First-person wand viewmodel — a 2D weapon pinned to the bottom-center of the HUD
## CanvasLayer (see ADR-0022). The wand itself is drawn art: `wand_body` carries the
## wooden stick and its burnt tip, while `wand_ember` is a greyscale glow modulated to
## the active spell's color. The muzzle flash and fizzle smoke stay procedural because
## they are animated per-frame. On top of that it adds motion — a gentle walk-bob driven
## by the player's speed, and a recoil kick on each cast.
##
## Motion is transform-only: walk-bob and recoil move `position`, which the renderer
## applies for free. _draw() re-runs only when the drawn pixels actually change — on a
## spell recolor and during the brief cast flash — never per movement frame.

## The player whose velocity drives the walk-bob. Editor-wired (ADR-0019). Reading
## continuous velocity each frame is a deliberate direct read, not an EventBus signal:
## per-frame state doesn't belong on the discrete-event bus (ADR-0002).
@export var player_body: CharacterBody3D

## The drawn wand, authored at 1:1 with the 640×360 viewport (ADR-0028). `wand_ember` is
## greyscale so modulating it by the spell color yields a glow that keeps its drawn
## shading; `wand_body` is never tinted. Editor-wired (ADR-0019).
@export var wand_body: Texture2D
@export var wand_ember: Texture2D

## Where the 96×96 canvas sits, relative to this Control's bottom-center, and where the
## ember sits within that canvas. Both are whole pixels so `tip_position()` is integral —
## a fractional tip would make the flash bloom's edge shimmer against the pixel-snapped
## sprite.
@export var sprite_offset: Vector2 = Vector2(4.0, -96.0)
@export var tip_offset: Vector2 = Vector2(28.0, 10.0)

## Sizes the procedural muzzle flash and fizzle smoke drawn over the ember, in pixels.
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

## Spent-wand fizzle: a quick damped sideways wiggle + a smoke puff at the tip, ~0.5s,
## so a dry wand reads as "nothing happened" (ADR-0023).
@export var fizzle_time: float = 0.5
@export var wiggle_distance: float = 6.0
@export var wiggle_shakes: float = 4.0  # full left-right oscillations over the fizzle

## Switch animation: the wand drops off-screen and rises back when a new wand is drawn
## or picked up (placeholder per ADR-0023's "nice to have").
@export var switch_time: float = 0.25
@export var switch_drop: float = 140.0

var _color: Color = Color.WHITE
var _bob_time: float = 0.0
var _rest_position: Vector2 = Vector2.ZERO
var _recoil: float = 0.0  # current downward recoil offset in pixels (0 at rest)
var _flash: float = 0.0   # 0..1 muzzle-flash intensity at the tip
var _wiggle: float = 0.0  # current sideways fizzle offset in pixels (0 at rest)
var _smoke: float = 0.0   # 0..1 fizzle smoke intensity at the tip
var _switch_offset: float = 0.0  # downward offset during a wand switch (0 at rest)
var _tween: Tween
var _fizzle_tween: Tween
var _switch_tween: Tween


func _ready() -> void:
	add_to_group("wand_viewmodel")
	_rest_position = position
	EventBus.active_spell_changed.connect(_on_active_spell_changed)
	EventBus.spell_cast.connect(_on_spell_cast)
	EventBus.spell_fizzled.connect(_on_spell_fizzled)
	EventBus.held_wand_changed.connect(_on_held_wand_changed)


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


## Fired when the player tries to cast a spent wand: wiggle + a smoke puff, no projectile.
func _on_spell_fizzled() -> void:
	if _fizzle_tween != null and _fizzle_tween.is_valid():
		_fizzle_tween.kill()
	_fizzle_tween = create_tween().set_parallel(true)
	# Drive a 0→1 phase clock for the damped wiggle (applied in _process) and fade smoke.
	_fizzle_tween.tween_method(_set_wiggle_phase, 0.0, 1.0, fizzle_time)
	_fizzle_tween.tween_method(_set_smoke, 1.0, 0.0, fizzle_time)


func _set_wiggle_phase(phase: float) -> void:
	# Damped sideways shake: amplitude eases to zero as the phase completes.
	_wiggle = sin(phase * TAU * wiggle_shakes) * wiggle_distance * (1.0 - phase)


func _set_smoke(value: float) -> void:
	_smoke = value
	queue_redraw()


## Fired when the held wand changes (draw / pickup): drop the wand off-screen and let it
## rise back into view.
func _on_held_wand_changed(_wand: Wand) -> void:
	if _switch_tween != null and _switch_tween.is_valid():
		_switch_tween.kill()
	_switch_offset = switch_drop
	_switch_tween = create_tween()
	_switch_tween.tween_property(self, "_switch_offset", 0.0, switch_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	# Transform-only: advance the bob clock and reposition. No queue_redraw() here.
	_bob_time += delta * bob_frequency
	var offset: Vector2 = bob_offset(_bob_time, _planar_speed(), bob_amplitude)
	offset.x += _wiggle
	offset.y += _recoil + _switch_offset
	position = snapped_position(_rest_position, offset)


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


## Snap to whole pixels. A sprite drawn at fractional coordinates resamples — rows of
## pixels duplicate and drop as it bobs, so the wand appears to warp. Static so it can be
## unit-tested without a node.
static func snapped_position(rest: Vector2, offset: Vector2) -> Vector2:
	return (rest + offset).round()


## Top-left of the wand canvas, anchored to the bottom-center of this Control's rect.
func _canvas_origin() -> Vector2:
	return Vector2(size.x * 0.5, size.y) + sprite_offset


## The burnt tip, where the procedural flash and smoke are anchored.
func tip_position() -> Vector2:
	return _canvas_origin() + tip_offset


func _draw() -> void:
	# The null guards are load-bearing despite the textures always being wired in HUD.tscn:
	# draw_texture() errors on a null texture, and unit tests build this node bare. Removing
	# them keeps the suite green and only fails at runtime.
	var origin: Vector2 = _canvas_origin()
	if wand_body != null:
		draw_texture(wand_body, origin)
	# Modulate multiplies, so a near-white greyscale ember comes out as the spell's color
	# with its drawn shading intact.
	if wand_ember != null:
		draw_texture(wand_ember, origin, _color)

	var tip: Vector2 = tip_position()

	# Muzzle flash: a bloom over the burnt tip while flashing, fading with _flash.
	if _flash > 0.0:
		var flash_color := Color(_color.r, _color.g, _color.b, _flash)
		draw_circle(tip, tip_radius + tip_radius * 2.0 * _flash, flash_color)

	# Fizzle smoke: a few translucent grey puffs drifting up off the tip, fading with
	# _smoke. Signals a spent wand without spawning anything.
	if _smoke > 0.0:
		for i in 3:
			var rise: float = float(i + 1) * tip_radius * 0.9
			var puff: Vector2 = tip - Vector2((float(i) - 1.0) * tip_radius * 0.5, rise)
			var grey := Color(0.7, 0.72, 0.75, _smoke * (1.0 - float(i) * 0.25))
			draw_circle(puff, tip_radius * (0.5 + float(i) * 0.25), grey)
