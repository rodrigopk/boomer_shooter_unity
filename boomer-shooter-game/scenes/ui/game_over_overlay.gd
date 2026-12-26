extends CanvasLayer

## Pause and win/lose presentation overlay (ADR-0015). Hidden until a terminal EventBus
## signal fires, then shows the outcome, pauses the game, and frees the mouse.
## Confirming returns to the title screen after resetting the run.
##
## Set this node's `process_mode` to PROCESS_MODE_ALWAYS in the editor (also set
## here defensively) so it keeps receiving input while the tree is paused.

const TITLE_SCENE := "res://scenes/ui/title_screen.tscn"
const FALL_SECONDS := 1.6 / 1.5
const FLOOR_HEIGHT := 0.12
const DEATH_TINT := Color(0.65, 0.0, 0.0, 0.45)

const Menu := preload("res://scenes/ui/menu.gd")
var _pause_menu: Menu
var _death_tween: Tween

# Resolved when the node enters the tree (the human-built scene supplies these);
# null in unit tests, where every access below is guarded.
@onready var _outcome_label: Label = get_node_or_null("Control/PanelContainer/VBoxContainer/OutcomeLabel")

# Testable state surface.
var is_showing: bool = false
var outcome_text: String = ""


func _ready() -> void:
	hide()
	var control := get_node_or_null("Control") as Control
	if control:
		control.hide()
		_pause_menu = Menu.new(true)
		_pause_menu.exit_requested.connect(_return_to_title)
		add_child(_pause_menu)
		control.theme = preload("res://assets/ui/menu_theme.tres")
	process_mode = Node.PROCESS_MODE_ALWAYS
	is_showing = false
	EventBus.player_died.connect(_on_player_died)
	EventBus.level_exit_reached.connect(_on_level_exit_reached)


func _on_player_died() -> void:
	_show("GAME OVER")


func _on_level_exit_reached() -> void:
	_show("YOU WIN!")


## Presents the overlay. Idempotent — only the first terminal event presents,
## so a death and a win racing in the same frame can't double-fire.
func _show(outcome: String) -> void:
	if is_showing:
		return
	is_showing = true
	outcome_text = outcome
	_apply_presentation()
	Log.info("GameOverOverlay", "%s" % outcome)


## Applies the visible state to the scene: shows the layer, sets the label,
## pauses the game, and frees the cursor. Guarded by is_inside_tree() so the
## pure state transition above stays unit-testable on a bare instance.
func _apply_presentation() -> void:
	if not is_inside_tree():
		return
	_pause_menu.hide()
	$Control.show()
	visible = true
	if _outcome_label != null:
		_outcome_label.text = outcome_text
	get_tree().paused = true
	# Free the cursor so the player can read the overlay; player.gd captures it
	# again on the next run.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if outcome_text == "GAME OVER":
		_play_death_sequence()


func _play_death_sequence() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var panel: Control = $Control/PanelContainer
	var tint: ColorRect = $Control/ColorRect
	panel.hide()
	tint.color = Color(DEATH_TINT, 0.0)

	# The camera is relative to the player's feet. Turn from the current aim
	# and level the view as it settles just above the floor.
	_death_tween = create_tween().set_parallel()
	_death_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_death_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var turn := Vector3(0.0, camera.rotation.y + PI, 0.0)
	_death_tween.tween_property(camera, "rotation", turn, FALL_SECONDS)
	_death_tween.tween_property(camera, "position:y", FLOOR_HEIGHT, FALL_SECONDS)
	_death_tween.tween_property(tint, "color", DEATH_TINT, FALL_SECONDS)
	_death_tween.chain().tween_callback(panel.show)


func _unhandled_input(event: InputEvent) -> void:
	if not is_showing and event.is_action_pressed("ui_cancel") and is_inside_tree():
		get_viewport().set_input_as_handled()
		# The layer keeps processing while gameplay is frozen.
		visible = not visible
		get_tree().paused = visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
		return
	if not is_showing or (_death_tween != null and _death_tween.is_running()):
		return
	if event.is_action_pressed("ui_accept"):
		_return_to_title()
		if is_inside_tree():
			get_viewport().set_input_as_handled()


## Unpause, reset the run (autoloads persist across scenes — see ADR-0015), and
## go back to the title screen.
func _return_to_title() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	tree.paused = false
	GameState.reset()
	Log.info("GameOverOverlay", "Returning to title")
	tree.change_scene_to_file(TITLE_SCENE)
