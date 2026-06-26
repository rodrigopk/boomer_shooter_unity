class_name Player
extends CharacterBody3D

# Horizontal movement speed in units per second.
@export var move_speed: float = 5.0
# Upward velocity applied the moment the player jumps.
@export var jump_velocity: float = 4.5
# Degrees of rotation applied per pixel of mouse movement.
@export var mouse_sensitivity: float = 0.1

# Faction allegiance (ADR-0024). The player is the sole member of the PLAYER
# faction — hostile to both enemy factions. Read by Factions.of() when the player
# deals damage, so enemies aggro whoever shot them.
var faction: int = Factions.Faction.PLAYER

# Pull the project-wide gravity value so jump/fall feel consistent with other physics.
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Fall-damage landing detection (ADR-0025). _fall_speed is the downward speed sampled
# the frame before landing; _was_on_floor lets us catch the airborne → grounded edge.
var _was_on_floor: bool = true
var _fall_speed: float = 0.0

# @onready means this is populated when the node enters the scene tree (_ready runs).
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	# Capture the cursor so mouse movement drives the camera instead of the OS pointer.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	# Join the faction group so enemy perception can enumerate the player as a
	# candidate target (ADR-0024). The legacy "player" group is kept elsewhere.
	add_to_group(Factions.group_name(faction))

	# Wire player health to GameState
	GameState.connect_to_player_health($Health)


func _unhandled_input(event: InputEvent) -> void:
	# Esc releases / re-captures the cursor (handy for debugging).
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Yaw: rotate the whole body left/right around the world Y axis.
		rotate_y(deg_to_rad(-event.relative.x * mouse_sensitivity))
		# Pitch: tilt the camera up/down; clamped to ±85° so the player can't flip over.
		_camera.rotate_x(deg_to_rad(-event.relative.y * mouse_sensitivity))
		_camera.rotation.x = clampf(_camera.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))


func _physics_process(delta: float) -> void:
	# Apply gravity when airborne; is_on_floor() uses the CharacterBody3D floor detection.
	if not is_on_floor():
		velocity.y -= _gravity * delta
		# Remember how fast we're falling; the last airborne frame ≈ the impact speed
		# (move_and_slide() will zero velocity.y on the landing collision, so sample now).
		_fall_speed = -velocity.y

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	# get_vector returns a normalized 2D direction from four digital inputs.
	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	# transform.basis converts the local axes into world space so movement is
	# always relative to the direction the player is facing.
	var direction: Vector3 = (
		transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	).normalized()

	if direction:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		# Smoothly decelerate to a stop when no key is held.
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		velocity.z = move_toward(velocity.z, 0.0, move_speed)

	move_and_slide()

	# Fall damage on the airborne → grounded transition (ADR-0025). We pass our live
	# jump_velocity so a future jump-height powerup raises the safe threshold in step
	# with the higher landing speed it produces, keeping boosted jumps harmless.
	if not _was_on_floor and is_on_floor():
		var dmg: int = FallDamage.damage_for_speed(_fall_speed, $Health.max_health, jump_velocity)
		if dmg > 0:
			$Health.take_damage(dmg)  # source = null: environmental, not an attack
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()
