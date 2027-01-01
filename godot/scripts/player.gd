extends CharacterBody3D

## Third-person detective controller. Keyboard + mouse, gamepad sticks and
## touch joysticks all drive the same movement path. The rig plays a locomotion
## state machine and the orbit camera collides with the world.

const Rig = preload("res://scripts/systems/character_rig.gd")
const WALK_SPEED := 3.4
const RUN_SPEED := 5.2
const SPRINT_SPEED := 7.4
const JUMP_VELOCITY := 4.4
const CAM_DISTANCE := 4.8
const CAM_HEIGHT := 1.55

var orbit: Node3D
var camera: Camera3D
var rig: Node3D
var yaw := 0.0
var pitch := 0.28
var mobile_joystick := Vector2.ZERO
var mobile_sprint := false
var driving := false
var step_timer := 0.0
var _cam_dist := CAM_DISTANCE
var _model_loaded := false

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	orbit = Node3D.new()
	orbit.name = "Orbit"
	orbit.top_level = true
	add_child(orbit)
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 68.0
	camera.near = 0.08
	camera.far = 520.0
	camera.current = true
	orbit.add_child(camera)
	rig = get_node_or_null("Rig")
	if rig == null:
		rig = Node3D.new()
		rig.name = "Rig"
		rig.set_script(Rig)
		add_child(rig)
	_setup_rig.call_deferred()
	_update_orbit(0.0)
	AudioManager.play_music("explore")

func _setup_rig() -> void:
	var player_def: Dictionary = GameState.characters.get("satoru", {})
	var model := str(player_def.get("model", "Smooth_Male_LongSleeve"))
	var palette: Dictionary = player_def.get("palette", {}) if typeof(player_def.get("palette", {})) == TYPE_DICTIONARY else {}
	rig.call("setup", model, palette)
	_model_loaded = bool(rig.call("has_real_model"))

func place_at(pos: Vector3, facing: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	rotation.y = facing
	yaw = facing
	pitch = 0.26
	_cam_dist = CAM_DISTANCE
	_update_orbit(0.0)
	if rig != null:
		rig.call("play_state", "idle")

func set_driving(value: bool) -> void:
	driving = value
	visible = not value
	collision_layer = 0 if value else 2
	set_physics_process(not value)
	if orbit != null:
		orbit.visible = not value

func leave_vehicle(car: Node3D) -> void:
	set_driving(false)
	var side := car.global_transform.basis.x * 2.2
	var p := car.global_position + side + Vector3(0, 0.4, 0)
	global_position = p
	velocity = Vector3.ZERO
	yaw = car.rotation.y
	_update_orbit(0.0)
	if camera != null:
		camera.current = true

func set_mobile_joystick(v: Vector2) -> void:
	mobile_joystick = v

func add_camera_delta(delta: Vector2) -> void:
	yaw -= delta.x * 0.006 * AudioManager.sensitivity
	var dy := delta.y * 0.005 * AudioManager.sensitivity
	pitch += -dy if AudioManager.invert_y else dy
	pitch = clamp(pitch, -0.35, 1.05)

func get_move_axis() -> Vector2:
	var x := 0.0
	var fwd := 0.0
	if not OS.has_feature("mobile") or mobile_joystick.length() < 0.05:
		var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		x += v.x
		fwd += -v.y
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		pass
	x += mobile_joystick.x
	fwd += -mobile_joystick.y
	var out := Vector2(x, fwd)
	if out.length() > 1.0:
		out = out.normalized()
	return out

func _unhandled_input(event: InputEvent) -> void:
	if driving or GameState.input_locked or GameState.paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		add_camera_delta(event.relative)

func _physics_process(delta: float) -> void:
	if driving or GameState.paused or GameState.input_locked:
		if rig != null and not driving:
			rig.call("play_state", "idle")
		_update_orbit(delta)
		return
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	if Input.is_action_just_pressed("jump") and is_on_floor() and not OS.has_feature("mobile"):
		velocity.y = JUMP_VELOCITY
		AudioManager.play_sfx("jump")
	axis_from_inputs()
	_update_orbit(delta)

func axis_from_inputs() -> void:
	var axis := get_move_axis()
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var dir := right * axis.x + fwd * axis.y
	var moving := dir.length() > 0.08
	var sprinting := (Input.is_action_pressed("sprint") or mobile_sprint) and moving
	var speed := SPRINT_SPEED if sprinting else (RUN_SPEED if axis.length() > 0.85 else WALK_SPEED)
	if moving:
		dir = dir.normalized()
		velocity.x = move_toward(velocity.x, dir.x * speed, 28.0 * delta_now())
		velocity.z = move_toward(velocity.z, dir.z * speed, 28.0 * delta_now())
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clamp(delta_now() * 10.0, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, 26.0 * delta_now())
		velocity.z = move_toward(velocity.z, 0.0, 26.0 * delta_now())
	move_and_slide()
	GameState.player_position = global_position
	GameState.player_rotation = rotation.y
	var planar := Vector2(velocity.x, velocity.z).length()
	if rig != null:
		if planar > 5.6:
			rig.call("play_state", "run")
		elif planar > 0.4:
			rig.call("play_state", "walk")
		else:
			rig.call("play_state", "idle")
	if planar > 0.6 and is_on_floor():
		step_timer -= delta_now()
		if step_timer <= 0.0:
			step_timer = 0.34 if planar < 5.0 else 0.26
			AudioManager.play_sfx("step")
	else:
		step_timer = 0.05

func delta_now() -> float:
	return get_physics_process_delta_time()

func _update_orbit(delta: float) -> void:
	if orbit == null:
		return
	var head := global_position + Vector3(0, CAM_HEIGHT, 0)
	orbit.global_position = head
	orbit.rotation = Vector3(-pitch, yaw, 0)
	# Camera collision: pull the camera in when a wall blocks the view.
	var want := CAM_DISTANCE
	var to := orbit.global_transform.basis.z * want + Vector3(0, 0.35, 0)
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(head, head + to)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			want = max(1.0, head.distance_to(hit["position"]) - 0.25)
	_cam_dist = move_toward(_cam_dist, want, max(12.0 * delta, 2.0))
	camera.position = Vector3(0, 0.35, _cam_dist)
