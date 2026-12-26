extends Area3D

const SMALL := preload("res://assets/textures/props/potion_small.png")
const MEDIUM := preload("res://assets/textures/props/potion_medium.png")

@export var medium: bool = false


func _ready() -> void:
	var vial: Sprite3D = $Vial
	vial.texture = MEDIUM if medium else SMALL
	vial.position.y = vial.texture.get_height() * vial.pixel_size * 0.5
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if is_queued_for_deletion() or not body.is_in_group("player"):
		return
	var health: Health = Health.of(body)
	if not health or health.is_dead() or health.current_health >= health.max_health:
		return
	queue_free()
	health.heal(roundi(health.max_health * (0.5 if medium else 0.25)))
	EventBus.potion_consumed.emit()
