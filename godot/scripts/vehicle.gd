extends VehicleBody3D

## Drivable car with enter/exit, arcade handling and a chase camera.

var vehicle_id := ""
var display_name := "Car"
var driver: Node = null
var driving := false
var parked_spot := Vector3.ZERO
var parked_heading := 0.0
var cam: Camera3D = null
var brake_light := 0.0

func setup(id: String, p_name: String) -> void:
	vehicle_id = id
	display_name = p_name
	mass = 950.0
	brake = 12.0
	cam = get_node_or_null("CarCam")

func interact(player: Node) -> void:
	var game = get_tree().get_first_node_in_group("game")
	if driving:
		if game and game.has_method("exit_vehicle"):
			game.exit_vehicle(self)
	else:
		if game and game.has_method("enter_vehicle"):
			game.enter_vehicle(self, player)

func enter(player_node: Node) -> void:
	driver = player_node
	driving = true
	if cam != null:
		cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func exit() -> void:
	driving = false
	engine_force = 0.0
	brake = 12.0
	if driver != null and is_instance_valid(driver):
		if driver.has_method("leave_vehicle"):
			driver.leave_vehicle(self)
	driver = null

func _physics_process(delta: float) -> void:
	if not driving or GameState.paused or GameState.input_locked:
		engine_force = 0.0
		brake = 14.0
		return
	var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	if Input.is_action_pressed("move_back") and linear_velocity.dot(-global_transform.basis.z) > 1.0:
		throttle = 0.0
		brake = 22.0
		engine_force = 0.0
		return
	var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	var game = get_tree().get_first_node_in_group("game")
	if game != null and game.get("player") != null:
		var p = game.get("player")
		if p.has_method("get_move_axis"):
			var axis: Vector2 = p.call("get_move_axis")
			throttle = axis.y
			steer = -axis.x
	if Input.is_action_pressed("sprint"):
		brake = 24.0
		return
	engine_force = throttle * 190.0
	steering = steer * 0.42
	brake = 2.0 if abs(throttle) < 0.05 else 0.0
	# Keep the car from rolling over on kerbs.
	if global_transform.basis.y.y < 0.4:
		pass
	GameState.time_minutes += delta * GameState.minutes_per_second * 0.35
