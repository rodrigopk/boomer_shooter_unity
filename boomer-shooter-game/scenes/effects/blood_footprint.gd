class_name BloodFootprint
extends Sprite3D

## One bloody boot print lying on the floor. It fades out and removes itself.

const HOLD: float = 2.0
const FADE: float = 1.5
## Lifts the print off the floor. Two surfaces at the same depth flicker ("z-fighting").
const LIFT: float = 0.015
## 32 texels per metre, like every other world surface (ADR-0028).
const PIXEL_SIZE: float = 1.0 / 32.0

## Prints ignore the level's lights, like enemy sprites do, because lit ones vanish on dark
## stone. Dimming them keeps them from glowing.
const DIM := Color(0.65, 0.65, 0.65)

const LEFT_BOOT := preload("res://assets/textures/blood/boot_print.png")

var _age: float = 0.0


## `normal` is the floor's facing direction and `heading` is where the walker is going.
static func create(at: Vector3, normal: Vector3, heading: Vector3, left: bool) -> BloodFootprint:
	var footprint := BloodFootprint.new()
	footprint.texture = LEFT_BOOT
	footprint.flip_h = not left
	footprint.pixel_size = PIXEL_SIZE
	footprint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	footprint.modulate = DIM
	# A sprite faces its own +Z with its top towards +Y: face it out of the floor, toe ahead.
	var forward: Vector3 = heading.slide(normal).normalized()
	footprint.top_level = true
	footprint.transform = Transform3D(
		Basis(forward.cross(normal), forward, normal), at + normal * LIFT)
	return footprint


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_age += delta
	modulate.a = clampf((HOLD + FADE - _age) / FADE, 0.0, 1.0)
	if _age >= HOLD + FADE:
		queue_free()
