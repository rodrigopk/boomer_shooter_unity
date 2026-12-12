extends AnimatedSprite3D

const SHATTER: StringName = &"shatter"
const PLAYER_AND_ENEMY_MASK: int = (1 << 1) | (1 << 2)

var _touched: bool = false


func _ready() -> void:
	animation_finished.connect(_on_animation_finished)

	# An overlap volume detects contact while letting actors walk through the ice.
	var trigger := Area3D.new()
	trigger.collision_layer = 0
	trigger.collision_mask = PLAYER_AND_ENEMY_MASK
	trigger.monitorable = false
	var collider := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	# Extend past the visible ice so the crack is visible before actors pass through.
	volume.size = Vector3(1.55, 1.8, 1.55)
	collider.shape = volume
	trigger.add_child(collider)
	trigger.body_entered.connect(_on_body_entered)
	add_child(trigger)


func _on_body_entered(body: Node3D) -> void:
	if _touched or body.is_queued_for_deletion():
		return
	var health: Health = Health.of(body)
	if health == null or health.is_dead():
		return
	_touched = true
	if not is_playing():
		_start_shatter()


func _on_animation_finished() -> void:
	if animation == SHATTER:
		queue_free()
	elif _touched:
		_start_shatter()


func _start_shatter() -> void:
	play(SHATTER)
	EventBus.frozen_enemy_shattered.emit()
