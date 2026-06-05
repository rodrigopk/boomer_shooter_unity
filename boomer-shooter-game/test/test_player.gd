extends GutTest

# Preload forces the script into scope regardless of class registry state.
const PlayerScript = preload("res://scenes/player/player.gd")


func test_player_script_exports_have_sane_defaults() -> void:
	# Instantiate via the preloaded script; _ready won't run until added to the tree.
	var player := PlayerScript.new()
	assert_gt(player.move_speed, 0.0, "move_speed must be positive")
	assert_gt(player.jump_velocity, 0.0, "jump_velocity must be positive")
	assert_gt(player.mouse_sensitivity, 0.0, "mouse_sensitivity must be positive")
	player.free()


func test_player_scene_has_camera3d_child() -> void:
	var scene: PackedScene = load("res://scenes/player/player.tscn")
	var instance: Node = scene.instantiate()
	add_child_autofree(instance)
	var camera: Node = instance.get_node_or_null("Camera3D")
	assert_not_null(camera, "Camera3D child must exist in player.tscn")
	assert_true(camera is Camera3D, "child must be a Camera3D node")
