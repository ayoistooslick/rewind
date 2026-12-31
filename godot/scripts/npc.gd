extends CharacterBody3D

var npc_id: String = ""
var display_name: String = ""
var schedule: Array = []
var dialogue_id: String = ""
var home_district: String = ""
var speed := 1.2

func setup(id: String, data: Dictionary) -> void:
	npc_id = id
	display_name = data.get("name", id)
	schedule = data.get("schedule", [])
	dialogue_id = id
	home_district = data.get("district", "")

func get_position_at(minutes: float) -> Vector3:
	if schedule.is_empty():
		return global_position
	var prev = schedule[0]
	var next = schedule[0]
	for i in range(schedule.size()):
		var e = schedule[i]
		var fm = float(e.get("from", 0))
		var to = float(e.get("to", fm))
		if minutes >= fm:
			prev = e
			if i + 1 < schedule.size():
				next = schedule[i + 1]
			else:
				next = e
		else:
			next = e
			break
	var x0 = float(prev.get("x", 0)) * 0.2
	var z0 = float(prev.get("z", 0)) * 0.2
	var x1 = float(next.get("x", 0)) * 0.2
	var z1 = float(next.get("z", 0)) * 0.2
	var p0 := Vector3(x0, 0, z0)
	var p1 := Vector3(x1, 0, z1)
	var fm0 = float(prev.get("from", minutes))
	var to0 = float(prev.get("to", fm0))
	if to0 <= fm0:
		return p0
	var t = clamp((minutes - fm0) / (to0 - fm0), 0.0, 1.0)
	return p0.lerp(p1, t)

func _physics_process(delta: float) -> void:
	if GameState.paused:
		return
	var target := get_position_at(GameState.time_minutes)
	target.y = 0
	global_position = global_position.lerp(target, clamp(delta * 2.0, 0.0, 1.0))
	var to := target - global_position
	if to.length() > 0.1:
		look_at(global_position + to, Vector3.UP)

func interact(player: Node) -> void:
	GameState.set_flag("talking_to", npc_id)
	var game = get_tree().get_first_node_in_group("game")
	if game and game.has_method("start_dialogue"):
		game.start_dialogue(npc_id)