extends RefCounted


## Plays a level-owned billboard once, even if the spell or its target is freed.
static func play(source: Node3D, frames: SpriteFrames, impact_position: Vector3) -> void:
	const ANIMATION: StringName = &"impact"
	if frames == null or not frames.has_animation(ANIMATION):
		return
	if frames.get_frame_count(ANIMATION) == 0 or frames.get_animation_loop(ANIMATION):
		return

	var burst: AnimatedSprite3D = AnimatedSprite3D.new()
	burst.name = "SpellImpact"
	burst.sprite_frames = frames
	burst.animation = ANIMATION
	burst.autoplay = ANIMATION
	burst.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	burst.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	burst.pixel_size = 0.025
	burst.top_level = true
	burst.position = impact_position
	burst.animation_finished.connect(burst.queue_free)
	var level: Node = source.get_tree().current_scene
	if level == null:
		level = source.get_parent()
	level.add_child.call_deferred(burst)
