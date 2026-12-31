extends VehicleBody3D

var driver: Node = null
var speed := 0.0

func _ready() -> void:
	pass

func interact(player: Node) -> void:
	if driver == null:
		enter(player)
	else:
		exit()

func enter(player: Node) -> void:
	driver = player
	player.visible = false
	player.set_physics_process(false)
	reparent(player)
	player.position = Vector3(0, 0.5, 0)
	AudioManager.play_ui()

func exit() -> void:
	if driver:
		driver.visible = true
		driver.set_physics_process(true)
		var gp := global_position + global_transform.basis.x * 2.0
		driver.global_position = gp
		driver.reparent(get_tree().current_scene.get_node("World") if get_tree().current_scene.has_node("World") else get_tree().current_scene)
		driver = null

func _physics_process(delta: float) -> void:
	if driver == null:
		engine_force = 0
		steering = 0
		return
	var throttle := 0.0
	var steer := 0.0
	if Input.is_action_pressed("move_forward"):
		throttle = 1.0
	if Input.is_action_pressed("move_back"):
		throttle = -1.0
	if Input.is_action_pressed("move_left"):
		steer = 0.4
	if Input.is_action_pressed("move_right"):
		steer = -0.4
	engine_force = throttle * 20.0
	steering = steer
	GameState.time_minutes += delta * GameState.minutes_per_second * 0.5