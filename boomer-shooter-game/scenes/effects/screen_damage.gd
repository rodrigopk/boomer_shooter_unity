class_name ScreenDamage
extends CanvasLayer

## Shows what just hurt the player at the screen edges (ADR-0036): a look per damage kind,
## in a light or heavy strength. It listens to the player's Health, so damage sources never
## start it themselves, and it never changes health.
##
## Every kind and strength has its own image and clock. That gives the overlap rules for
## free: a light hit can't weaken or extend a heavy one, and different kinds show together.
##
## Its layer is 0: above the 3D view and below the HUD, which is on layer 1.

## Hits of at least this many HP are heavy.
const HEAVY_DAMAGE: int = 20
const LIGHT_DURATION: float = 1.0
const HEAVY_DURATION: float = 2.0
## An effect fades over this share of its duration, at the end.
const FADE_SHARE: float = 0.5
## Kinds without light art of their own show the heavy image at this opacity.
const LIGHT_OPACITY: float = 0.6

const HEAVY_ART: Dictionary[Health.DamageKind, Texture2D] = {
	Health.DamageKind.CUT: preload("res://assets/textures/blood/screen_blood.png"),
	Health.DamageKind.SHOCK: preload("res://assets/textures/screen_damage/shock.png"),
	Health.DamageKind.IMPACT: preload("res://assets/textures/screen_damage/impact.png"),
}
## Droplets picked from the heavy image, so the two line up when both are showing.
const LIGHT_ART: Dictionary[Health.DamageKind, Texture2D] = {
	Health.DamageKind.CUT: preload("res://assets/textures/blood/screen_blood_light.png"),
}

@export var health: Health

## Seconds left for each kind that has been shown, by strength.
var _light_left: Dictionary[Health.DamageKind, float] = {}
var _heavy_left: Dictionary[Health.DamageKind, float] = {}
var _light_rects: Dictionary[Health.DamageKind, TextureRect] = {}
var _heavy_rects: Dictionary[Health.DamageKind, TextureRect] = {}


func _ready() -> void:
	for kind: Health.DamageKind in HEAVY_ART:
		_light_rects[kind] = _add_rect(texture_for(kind, false))
		_heavy_rects[kind] = _add_rect(texture_for(kind, true))
	if health == null:
		Log.warn("ScreenDamage", "no health assigned, so hits will not show")
		return
	health.damaged.connect(_on_damaged)


func _process(delta: float) -> void:
	advance(delta)


static func is_heavy(amount: int) -> bool:
	return amount >= HEAVY_DAMAGE


static func texture_for(kind: Health.DamageKind, heavy: bool) -> Texture2D:
	return HEAVY_ART[kind] if heavy or not LIGHT_ART.has(kind) else LIGHT_ART[kind]


## Counts every effect down and fades it.
func advance(delta: float) -> void:
	for clocks: Dictionary in [_light_left, _heavy_left]:
		for kind: Health.DamageKind in clocks:
			clocks[kind] = maxf(clocks[kind] - delta, 0.0)
	_refresh()


## How solid an effect is now, from 0 to 1.
func opacity(kind: Health.DamageKind, heavy: bool) -> float:
	var left: float = (_heavy_left if heavy else _light_left).get(kind, 0.0)
	var duration: float = HEAVY_DURATION if heavy else LIGHT_DURATION
	var full: float = 1.0 if heavy or LIGHT_ART.has(kind) else LIGHT_OPACITY
	return clampf(left / (duration * FADE_SHARE), 0.0, 1.0) * full


func _on_damaged(amount: int, _source: Node) -> void:
	if is_heavy(amount):
		_heavy_left[health.last_damage_kind] = HEAVY_DURATION
	else:
		_light_left[health.last_damage_kind] = LIGHT_DURATION
	_refresh()


func _refresh() -> void:
	for kind: Health.DamageKind in HEAVY_ART:
		_fade(_light_rects[kind], opacity(kind, false))
		_fade(_heavy_rects[kind], opacity(kind, true))


func _fade(rect: TextureRect, amount: float) -> void:
	rect.visible = amount > 0.0
	rect.modulate.a = amount


func _add_rect(texture: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	add_child(rect)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect
