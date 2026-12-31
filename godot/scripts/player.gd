extends CharacterBody3D

const SPEED := 4.5
const SPRINT_SPEED := 7.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENS := 0.003

var camera_pivot: Node3D
var camera: Camera3D
var yaw := 0.0
var pitch := 0.15
var interaction_target: Node = null
var mobile_joystick := Vector2.ZERO
var mobile_camera_delta := Vector2.ZERO

func _ready() -> void:
	camera_pivot = $CameraPivot
	camera = $CameraPivot/Camera3D
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if GameState.input_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * MOUSE_SENS
		pitch -= event.relative.y * MOUSE_SENS
		pitch = clamp(pitch, -0.6, 0.8)
		rotation.y = yaw
		camera_pivot.rotation.x = pitch
	if event.is_action_pressed("interact"):
		try_interact()

func set_mobile_joystick(v: Vector2) -> void:
	mobile_joystick = v

func add_mobile_camera(delta: Vector2) -> void:
	mobile_camera_delta += delta

func _physics_process(delta: float) -> void:
	if GameState.input_locked or GameState.paused:
		return
	# gravity
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		AudioManager.play_sfx("jump")

	var input_dir := Vector2.ZERO
	if not OS.has_feature("mobile"):
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input_dir += mobile_joystick
	input_dir = input_dir.limit_length(1.0)
	var basis := transform.basis
	var dir := (basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else SPEED
	if dir != Vector3.ZERO:
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		velocity.z = move_toward(velocity.z, 0, speed)

	# mobile camera
	if mobile_camera_delta.length() > 0:
		yaw -= mobile_camera_delta.x * 0.005
		pitch -= mobile_camera_delta.y * 0.005
		pitch = clamp(pitch, -0.6, 0.8)
		rotation.y = yaw
		camera_pivot.rotation.x = pitch
		mobile_camera_delta = Vector2.ZERO

	move_and_slide()
	GameState.player_position = global_position
	GameState.player_rotation = rotation.y
	update_interaction()

func try_interact() -> void:
	if interaction_target and interaction_target.has_method("interact"):
		interaction_target.interact(self)

func update_interaction() -> void:
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from + -camera.global_transform.basis.z * 3.0
	var params := PhysicsRayQueryParameters3D.create(from, to)
	params.collide_with_areas = true
	var hit := space.intersect_ray(params)
	interaction_target = null
	if hit and hit.collider and hit.collider.has_method("interact"):
		interaction_target = hit.collider