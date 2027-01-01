extends Node3D

## REWIND — main game controller. Wires world, player, cinematics, investigation
## systems, time loop and endings together.

const WorldBuilder = preload("res://scripts/world_builder.gd")
const GameUI = preload("res://scripts/ui/game_ui.gd")
const EXIT_SIDE := {"hq": -1.0, "cafe": -1.0, "kayo_apt": -1.0, "sachiko": -1.0, "annex": -1.0, "medical": 1.0, "transit": 1.0, "pump": -1.0}
const REWIND_SECONDS := 6.5

var world: Node3D
var player: CharacterBody3D
var ui: CanvasLayer
var cine_cam: Camera3D
var dialogue_active := false
var dialogue_tree: Dictionary = {}
var dialogue_node_id := ""
var dialogue_npc_id := ""
var dialogue_npc: Node3D = null
var dialogue_choices: Array = []
var dialogue_speaker_id := ""
var inspect_current: Dictionary = {}
var modal := ""
var ending_active := false
var rewinding := false
var transitioning := false
var driving_car: Node3D = null
var best_interactable: Dictionary = {}
var best_npc: Node3D = null
var best_vehicle: Node3D = null
var joystick_touch := -1
var camera_touch := -1
var joystick_center := Vector2.ZERO
var pulse_t := 0.0
var hud_timer := 0.0
var time_sync_timer := 0.0
var weather_bucket := -1
var current_rain := 0.12
var spoke_once := false

func _ready() -> void:
	add_to_group("game")
	GameState.paused = false
	GameState.input_locked = false
	GameState.loading = false
	# Cinematic camera.
	cine_cam = Camera3D.new()
	cine_cam.name = "CineCam"
	cine_cam.fov = 48.0
	cine_cam.near = 0.08
	cine_cam.far = 320.0
	cine_cam.current = false
	add_child(cine_cam)
	# World.
	world = Node3D.new()
	world.name = "World"
	world.set_script(WorldBuilder)
	add_child(world)
	world.call("build")
	# Player.
	var ps = load("res://scenes/player.tscn") as PackedScene
	player = ps.instantiate()
	player.name = "Player"
	add_child(player)
	# UI.
	ui = GameUI.new()
	ui.name = "UI"
	add_child(ui)
	ui.call("setup", self)
	GameState.notify.connect(_on_notify)
	# Place the detective according to the current zone.
	var zone := GameState.current_zone
	if zone == "city":
		player.place_at(GameState.player_position if GameState.player_position.length() > 0.1 else Vector3(float(GameState.player_start.get("x", 8)), 0.12, float(GameState.player_start.get("z", 7))), PI)
		world.set_zone("city")
	else:
		var sp: Dictionary = world.spawns.get(zone, {"pos": Vector3(8, 0.1, 8), "facing": 0.0})
		player.place_at(sp["pos"], float(sp["facing"]))
		world.set_zone(zone)
	# Audio.
	AudioManager.play_music("explore")
	AudioManager.play_ambient("rain" if zone == "city" else "interior")
	_update_weather(true)
	# Opening beat.
	if not spoke_once and GameState.time_minutes <= GameState.start_minutes + 5.0 and GameState.loop_count == 0:
		spoke_once = true
		if GameState.links.is_empty() and GameState.discovered_evidence_ids().is_empty():
			GameState.record_timeline("08:00 — The shift begins. Kayo Hinazuki is missing.", "event")
			ui.call("toast", "CASE 24-117", "Kayo Hinazuki has been missing for three nights. You have until 08:00 tomorrow.", "info")
			ui.call("toast", "CONTROLS", "WASD move · Shift sprint · E interact · Tab notebook · B evidence board · M map · F drive · Esc menu", "info")
	GameState.save_to_disk()
	_update_cursor()
	_update_hud(true)

func _on_notify(title: String, body: String, tone: String) -> void:
	if ui != null:
		ui.call("toast", title, body, tone)

func _update_cursor() -> void:
	var touch: bool = bool(ui.get("touch_mode"))
	if OS.has_feature("mobile") or touch:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# --------------------------------- input ---------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if ending_active or rewinding:
		return
	if event.is_action_pressed("pause"):
		if ui.call("any_modal_open") and ui.get("inspect_layer").visible:
			close_inspect()
		elif ui.get("dialogue_layer").visible:
			return
		else:
			toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if modal != "" or GameState.paused:
		if event.is_action_pressed("notebook") and modal == "notebook":
			toggle_notebook()
		elif event.is_action_pressed("evidence_board") and modal == "board":
			toggle_board()
		elif event.is_action_pressed("map") and modal == "map":
			toggle_map()
		return
	if ui.get("inspect_layer").visible:
		if event.is_action_pressed("interact"):
			on_inspect_primary()
		return
	if dialogue_active:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			on_dialogue_advance()
		return
	if event.is_action_pressed("interact"):
		on_interact_pressed()
	elif event.is_action_pressed("vehicle"):
		if driving_car != null:
			exit_vehicle(driving_car)
		elif best_vehicle != null:
			enter_vehicle(best_vehicle, player)
	elif event.is_action_pressed("notebook"):
		toggle_notebook()
	elif event.is_action_pressed("evidence_board"):
		toggle_board()
	elif event.is_action_pressed("map"):
		toggle_map()

func _input(event: InputEvent) -> void:
	if not bool(ui.get("touch_mode")) or ending_active or rewinding or GameState.paused:
		return
	if modal != "" or dialogue_active or ui.get("inspect_layer").visible:
		joystick_touch = -1
		camera_touch = -1
		return
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			if joystick_touch == -1 and event.position.x < vp.x * 0.42 and event.position.y > vp.y * 0.32:
				joystick_touch = event.index
				var joy = ui.get("joystick")
				joystick_center = joy.get_global_rect().get_center() if joy != null else Vector2(106, vp.y - 116)
				_apply_joystick(event.position)
			elif camera_touch == -1 and event.position.x > vp.x * 0.42 and event.position.y > 80 and event.position.y < vp.y - 220:
				camera_touch = event.index
		else:
			if event.index == joystick_touch:
				joystick_touch = -1
				player.set_mobile_joystick(Vector2.ZERO)
				ui.call("set_joystick", Vector2.ZERO, false)
			if event.index == camera_touch:
				camera_touch = -1
	elif event is InputEventScreenDrag:
		if event.index == joystick_touch:
			_apply_joystick(event.position)
		elif event.index == camera_touch:
			player.add_camera_delta(event.relative)

func _apply_joystick(pos: Vector2) -> void:
	var v: Vector2 = (pos - joystick_center) / 62.0
	if v.length() > 1.0:
		v = v.normalized()
	if joystick_touch == -1:
		v = Vector2.ZERO
	player.set_mobile_joystick(v)
	ui.call("set_joystick", v, joystick_touch != -1)

func set_mobile_sprint(on: bool) -> void:
	if player != null:
		player.mobile_sprint = on

# -------------------------------- process --------------------------------

func _process(delta: float) -> void:
	pulse_t += delta
	if ending_active or rewinding:
		return
	var paused := GameState.paused or modal != ""
	if paused:
		return
	# Clock runs while exploring grid and talking; it stops in menus.
	GameState.time_minutes += delta * GameState.minutes_per_second
	GameState.time_changed.emit(GameState.time_minutes)
	# Weather, time and markers.
	time_sync_timer -= delta
	if time_sync_timer <= 0.0:
		time_sync_timer = 0.4
		_update_weather()
		if world != null:
			world.call("update_time", GameState.time_minutes)
		GameState.current_district = GameState.district_at(player.global_position) if GameState.current_zone == "city" else str(GameState.place_for_zone(GameState.current_zone).get("district", "central"))
	if world != null:
		var rain = world.get("rain")
		if rain != null:
			rain.global_position = player.global_position + Vector3(0, 9, 0)
		world.call("update_markers", GameState.current_zone, pulse_t)
	# Time events.
	_check_time_events()
	# HUD + interaction prompt.
	hud_timer -= delta
	if hud_timer <= 0.0:
		hud_timer = 0.15
		_update_hud()
	_update_interaction()
	# Dialogue camera.
	if dialogue_active:
		_update_dialogue_camera(delta)
	# Deadline.
	if not ending_active and GameState.time_minutes >= GameState.deadline_minutes:
		var kind := "C" if (GameState.suspect == "gaku" and not GameState.valid_case()) else "B"
		trigger_ending(kind)

func _update_weather(force: bool = false) -> void:
	var m := fposmod(GameState.time_minutes, 1440.0)
	var bucket := 0 if m < 720.0 else (1 if m < 1140.0 else 2)
	if bucket == weather_bucket and not force:
		return
	weather_bucket = bucket
	current_rain = [0.12, 0.62, 0.95][bucket]
	if world != null:
		world.call("set_rain", current_rain)

func _check_time_events() -> void:
	for e in GameState.time_events:
		var eid := str(e.get("id", ""))
		if GameState.received_events.has(eid):
			continue
		if GameState.time_minutes < float(e.get("minute", 99999)):
			continue
		GameState.received_events[eid] = true
		var tone := str(e.get("tone", "info"))
		var title := str(e.get("title", "UPDATE"))
		var body := str(e.get("body", ""))
		ui.call("toast", title, body, "alert" if tone in ["warning", "dispatch"] else ("link" if tone == "lead" else tone))
		GameState.record_timeline("%s: %s" % [title, body], "event")
		if tone in ["warning", "dispatch"]:
			AudioManager.play_sfx("alert")
		GameState.save_to_disk()

func current_objective() -> String:
	if GameState.suspect == "gaku" and GameState.valid_case():
		if not bool(GameState.flags.get("caseTransmitted", false)):
			return "Transmit the case file from the evidence board (B)."
		if not bool(GameState.flags.get("backupOrdered", false)):
			return "Request tactical backup from the evidence board (B)."
		return "Reach Pump Station 9 before Gaku moves Kayo."
	if GameState.is_case_compromised():
		return "The case file is compromised. Find another way to bring Kayo home."
	for lead in GameState.leads:
		var lid := str(lead.get("id", ""))
		if _lead_done(lid):
			continue
		return str(lead.get("label", ""))
	if GameState.suspect == "":
		return "Review the evidence board (B) and decide who to name."
	return "Keep building the case. Compare evidence to find contradictions."

func _lead_done(lead_id: String) -> bool:
	match lead_id:
		"lead_gaku": return bool(GameState.flags.get("met_gaku", false))
		"lead_casefile": return GameState.evidence.get("kayo_case_file", {}).get("discovered", false)
		"lead_annex": return GameState.evidence.get("access_log", {}).get("discovered", false)
		"lead_kayo": return GameState.evidence.get("kayo_diary", {}).get("discovered", false) or GameState.evidence.get("kayo_calendar", {}).get("discovered", false)
		"lead_airi": return GameState.evidence.get("van_photo", {}).get("discovered", false) or GameState.evidence.get("airi_statement", {}).get("discovered", false)
		"lead_kenya": return GameState.evidence.get("transit_garage_log", {}).get("discovered", false) or GameState.evidence.get("van_signout", {}).get("discovered", false)
		"lead_hiromi": return GameState.evidence.get("hiromi_statement", {}).get("discovered", false) or GameState.evidence.get("triage_record", {}).get("discovered", false)
		"lead_sachiko": return GameState.evidence.get("sachiko_statement", {}).get("discovered", false) or GameState.evidence.get("harborlight_clipping", {}).get("discovered", false)
		"lead_board": return GameState.links.size() >= 1
		"lead_pump": return GameState.evidence.get("pump_holding_evidence", {}).get("discovered", false)
	return false

func _update_hud(force: bool = false) -> void:
	if ui == null:
		return
	var zone := GameState.current_zone
	var loc := "Veyra · City Streets"
	if zone != "city":
		loc = str(GameState.place_for_zone(zone).get("name", zone))
	else:
		loc = str(GameState.district_def(GameState.current_district).get("name", "Central District"))
	var dist := str(GameState.district_def(GameState.current_district).get("name", "Central District"))
	ui.call("update_status", {
		"clock": GameState.clock_label(),
		"loop": GameState.display_loop(),
		"deadline": GameState.deadline_label(),
		"district": dist,
		"location": loc,
		"objective": "▸ " + current_objective(),
		"minutes": GameState.time_minutes,
	})

# ------------------------------ interaction ------------------------------

func _update_interaction() -> void:
	best_interactable = {}
	best_npc = null
	best_vehicle = null
	if player == null or driving_car != null or dialogue_active or modal != "" or GameState.paused or ui.get("inspect_layer").visible:
		ui.call("set_prompt", "")
		return
	var p: Vector3 = player.global_position
	var zone := GameState.current_zone
	# Named cast nearby.
	var best_d := 3.1
	for n in world.npcs:
		var npc := n as Node3D
		if npc == null or not npc.visible:
			continue
		if str(npc.get("slot_zone")) != zone:
			continue
		var d: float = npc.global_position.distance_to(p)
		if d < best_d:
			best_d = d
			best_npc = npc
	# Examine points, doors, exits, board.
	var best_radius := 0.0
	for it in world.interactables:
		if str(it.get("zone", "")) != zone:
			continue
		var pos: Vector3 = it["pos"]
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d <= float(it.get("radius", 2.0)):
			if best_interactable.is_empty() or d < best_radius:
				best_interactable = it
				best_radius = d
	# The closest thing to the player wins, so a witness standing beside a desk
	# never blocks the object you are trying to examine.
	if best_npc != null and (best_interactable.is_empty() or best_d <= best_radius):
		best_interactable = {}
		ui.call("set_prompt", "Talk to %s" % str(best_npc.get("short_name")), str(best_npc.get("slot_activity")), "E")
		_update_interact_button("TALK")
		return
	best_npc = null
	if not best_interactable.is_empty():
		var kind := str(best_interactable.get("kind", ""))
		if kind == "inspect":
			var data: Dictionary = best_interactable.get("data", {})
			var collected := _is_collected(data)
			ui.call("set_prompt", ("Review — " if collected else "Inspect — ") + str(best_interactable.get("label", "")), str(data.get("subtitle", "")), "E")
		else:
			ui.call("set_prompt", str(best_interactable.get("label", "Interact")), "", "E")
		_update_interact_button("USE")
		return
	# Vehicles.
	if zone == "city":
		for v in world.vehicles:
			var car := v as Node3D
			if car == null:
				continue
			if str(car.get("vehicle_id")) == "police_cruiser" or true:
				var d: float = car.global_position.distance_to(p)
				if d < 3.6:
					best_vehicle = car
					break
	if best_vehicle != null:
		ui.call("set_prompt", "Drive — %s" % str(best_vehicle.get("display_name")), "", "F")
		_update_interact_button("DRIVE")
		return
	ui.call("set_prompt", "")
	_update_interact_button("USE")

func _update_interact_button(text: String) -> void:
	if ui != null and ui.get("interact_btn") != null:
		var b: Button = ui.get("interact_btn")
		if not driving_car:
			b.text = text
		else:
			b.text = "EXIT"

func on_interact_pressed() -> void:
	if ending_active or rewinding or GameState.paused:
		return
	if ui.get("inspect_layer").visible:
		on_inspect_primary()
		return
	if dialogue_active:
		on_dialogue_advance()
		return
	if modal != "":
		return
	if driving_car != null:
		exit_vehicle(driving_car)
		return
	if best_npc != null:
		start_dialogue(str(best_npc.get("npc_id")))
		return
	if not best_interactable.is_empty():
		use_interactable(best_interactable)
		return
	if best_vehicle != null:
		enter_vehicle(best_vehicle, player)

func use_interactable(it: Dictionary) -> void:
	var kind := str(it.get("kind", ""))
	match kind:
		"inspect":
			open_inspect(it.get("data", {}))
		"door":
			enter_place(str(it.get("place_id", "")))
		"exit":
			exit_place()
		"board":
			toggle_board()

# -------------------------------- inspect --------------------------------

func _is_collected(data: Dictionary) -> bool:
	var ev_id := str(data.get("evidence_id", ""))
	var mem_id := str(data.get("memory_id", ""))
	if ev_id != "":
		return GameState.evidence.has(ev_id) and bool(GameState.evidence[ev_id].discovered)
	if mem_id != "":
		return GameState.archive_memory.has(mem_id)
	return bool(GameState.flags.get("observed_" + str(data.get("id", "")), false))

func _inspect_primary_label(data: Dictionary, collected: bool) -> String:
	if collected:
		return "Collected ✓"
	var ev_id := str(data.get("evidence_id", ""))
	var mem_id := str(data.get("memory_id", ""))
	if ev_id != "":
		return "Photograph & log evidence" if str(data.get("primary_kind", "")) == "photograph" else "Examine & log evidence"
	if mem_id != "":
		return "Observe & remember"
	return "Record observation"

func open_inspect(data: Dictionary) -> void:
	if data.is_empty():
		return
	inspect_current = data
	GameState.input_locked = true
	var collected := _is_collected(data)
	var status := ""
	if collected:
		if str(data.get("evidence_id", "")) != "":
			status = "EVIDENCE LOGGED · " + str(data.get("title", ""))
		elif str(data.get("memory_id", "")) != "":
			status = "MEMORY RECORDED"
		else:
			status = "OBSERVATION RECORDED"
	else:
		status = "Not yet logged. Examine it to record what you see."
	ui.call("show_inspect", data, collected, _inspect_primary_label(data, collected), status)
	AudioManager.play_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_cursor_keep_open()

func _update_cursor_keep_open() -> void:
	if not bool(ui.get("touch_mode")) and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func on_inspect_primary() -> void:
	if inspect_current.is_empty():
		return
	if _is_collected(inspect_current):
		return
	var data := inspect_current
	var ev_id := str(data.get("evidence_id", ""))
	var mem_id := str(data.get("memory_id", ""))
	var text := str(data.get("collect_text", ""))
	if ev_id != "" and GameState.discover_evidence(ev_id):
		var ev: Dictionary = GameState.evidence.get(ev_id, {})
		ui.call("toast", "EVIDENCE LOGGED", str(ev.get("title", ev_id)), "evidence")
		AudioManager.play_sfx("pickup")
	if mem_id != "" and GameState.discover_memory(mem_id):
		var mem: Dictionary = GameState.memories.get(mem_id, {})
		if ev_id == "":
			ui.call("toast", "MEMORY", str(mem.get("text", "")), "memory")
		AudioManager.play_sfx("memory")
	if ev_id == "" and mem_id == "":
		GameState.flags["observed_" + str(data.get("id", ""))] = true
		GameState.add_note(text, "my_notes")
		ui.call("toast", "OBSERVATION RECORDED", "Added to My Notebook.", "info")
		AudioManager.play_sfx("pickup")
	if player != null and player.get("rig") != null:
		player.get("rig").call("gesture", "reach")
	AudioManager.play_ui()
	ui.call("update_inspect", true, "EVIDENCE LOGGED · " + str(data.get("title", "")) if ev_id != "" else ("MEMORY RECORDED" if mem_id != "" else "OBSERVATION RECORDED"), _inspect_primary_label(data, true))
	GameState.save_to_disk()

func close_inspect() -> void:
	ui.call("hide_inspect")
	inspect_current = {}
	on_modal_closed()

func on_modal_closed() -> void:
	if dialogue_active:
		return
	modal = ""
	GameState.input_locked = false
	_update_cursor()
	_update_hud()

# ------------------------------- dialogue --------------------------------

func start_dialogue(npc_id: String) -> void:
	if dialogue_active or ending_active or rewinding:
		return
	dialogue_npc_id = npc_id
	dialogue_npc = null
	for n in world.npcs:
		if str(n.get("npc_id")) == npc_id:
			dialogue_npc = n
			break
	GameState.dialogue_context = GameState.build_dialogue_context()
	dialogue_tree = DialogueManager.get_dialogue_tree(npc_id, GameState.dialogue_context)
	dialogue_node_id = str(dialogue_tree.get("start", "end"))
	dialogue_active = true
	GameState.input_locked = true
	ui.call("set_letterbox", true)
	ui.call("set_prompt", "")
	AudioManager.play_ui()
	if dialogue_npc != null:
		dialogue_npc.call("begin_talk", player)
	if player != null and player.camera != null:
		player.camera.current = false
	cine_cam.current = true
	_snap_dialogue_camera()
	_show_dialogue_node()

func _speaker_info(speaker_id: String) -> Array:
	var c: Dictionary = GameState.characters.get(speaker_id, {})
	return [str(c.get("name", speaker_id.capitalize())), str(c.get("role", ""))]

func _show_dialogue_node() -> void:
	var nodes: Dictionary = dialogue_tree.get("nodes", {})
	var node: Dictionary = nodes.get(dialogue_node_id, {})
	if node.is_empty():
		end_dialogue()
		return
	GameState.dialogue_context = GameState.build_dialogue_context()
	var speaker_id := str(node.get("speaker", dialogue_npc_id))
	dialogue_speaker_id = speaker_id
	var info := _speaker_info(speaker_id)
	if node.has("effect"):
		GameState.apply_effect(node.get("effect"))
	# Filter choices by their conditions.
	dialogue_choices = []
	var all_choices: Array = node.get("choices", [])
	for ch in all_choices:
		if ch.has("cond") and not DialogueManager.eval_cond(ch.get("cond"), GameState.dialogue_context):
			continue
		dialogue_choices.append(ch)
	var can_continue: bool = not bool(node.get("end", false)) or dialogue_choices.is_empty()
	if node.has("next"):
		can_continue = true
	if node.get("end", false) and dialogue_choices.is_empty():
		can_continue = true
	ui.call("show_dialogue", info[0], info[1], str(node.get("text", "")), dialogue_choices, can_continue)
	# Performance: the speaker gestures, the listener rests.
	if dialogue_npc != null:
		if speaker_id == dialogue_npc_id:
			dialogue_npc.call("speak_gesture")
		else:
			dialogue_npc.call("listen_pose")
	if player != null and player.get("rig") != null and speaker_id == "satoru":
		player.get("rig").call("gesture", "nod")

func on_dialogue_advance() -> void:
	if not dialogue_active:
		return
	if bool(ui.get("revealing")):
		ui.call("finish_reveal")
		return
	if dialogue_choices.size() > 0:
		return
	var nodes: Dictionary = dialogue_tree.get("nodes", {})
	var node: Dictionary = nodes.get(dialogue_node_id, {})
	if node.has("next"):
		goto_dialogue_node(str(node.get("next")))
	else:
		end_dialogue()

func on_dialogue_choice(index: int) -> void:
	if not dialogue_active or index < 0 or index >= dialogue_choices.size():
		return
	var ch: Dictionary = dialogue_choices[index]
	var next_id := str(ch.get("next", "end"))
	goto_dialogue_node(next_id)

func goto_dialogue_node(id: String) -> void:
	if id == "end" or id == "":
		end_dialogue()
		return
	dialogue_node_id = id
	_show_dialogue_node()

func end_dialogue() -> void:
	if not dialogue_active:
		return
	dialogue_active = false
	dialogue_choices = []
	ui.call("hide_dialogue")
	ui.call("set_letterbox", false)
	if dialogue_npc != null:
		dialogue_npc.call("end_talk")
	dialogue_npc = null
	if player != null:
		if player.camera != null:
			player.camera.current = true
		if player.get("rig") != null:
			player.get("rig").call("force_state", "idle", 0.25)
	cine_cam.current = false
	GameState.input_locked = false
	GameState.save_to_disk()
	_update_cursor()
	_update_hud()

func _snap_dialogue_camera() -> void:
	if dialogue_npc == null or player == null:
		return
	var cpos := _dialogue_cam_targets()
	cine_cam.global_position = cpos[0]
	cine_cam.look_at(cpos[1], Vector3.UP)

func _dialogue_cam_targets() -> Array:
	var focus_npc := dialogue_speaker_id == dialogue_npc_id or dialogue_speaker_id == ""
	var target_node: Node3D = dialogue_npc if focus_npc and dialogue_npc != null else player
	var other_node: Node3D = player if focus_npc else dialogue_npc
	if target_node == null or other_node == null:
		return [global_position + Vector3(0, 2, 3), global_position + Vector3(0, 1.4, 0)]
	var tpos: Vector3 = target_node.global_position + Vector3(0, 1.42, 0)
	var opos: Vector3 = other_node.global_position + Vector3(0, 1.5, 0)
	var dir := tpos - opos
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = Vector3(0, 0, -1)
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var cam_pos := opos - dir * 1.25 + side * 0.72 + Vector3(0, 0.12, 0)
	var look_pos := tpos + Vector3(0, 0.02, 0)
	return [cam_pos, look_pos, side]

func _update_dialogue_camera(delta: float) -> void:
	if dialogue_npc == null or player == null:
		return
	if bool(ui.get("revealing")):
		pass
	var t := _dialogue_cam_targets()
	if t.size() < 2:
		return
	var want_pos: Vector3 = t[0]
	var look_pos: Vector3 = t[1]
	var k: float = clamp(delta * 3.4, 0.0, 1.0)
	cine_cam.global_position = cine_cam.global_position.lerp(want_pos, k)
	var cur_rot := cine_cam.global_transform.basis.get_rotation_quaternion()
	var want_basis := Transform3D().looking_at(look_pos - cine_cam.global_position, Vector3.UP).basis
	var want_rot := want_basis.get_rotation_quaternion()
	cine_cam.global_transform.basis = Basis(cur_rot.slerp(want_rot, k))

# --------------------------------- modals --------------------------------

func toggle_notebook() -> void:
	if dialogue_active or ending_active or rewinding or GameState.paused:
		return
	_toggle_modal("notebook", "notebook_ui")

func toggle_board() -> void:
	if dialogue_active or ending_active or rewinding or GameState.paused:
		return
	_toggle_modal("board", "board_ui")

func toggle_map() -> void:
	if dialogue_active or ending_active or rewinding or GameState.paused:
		return
	_toggle_modal("map", "map_ui")

func _toggle_modal(which: String, panel_prop: String) -> void:
	AudioManager.play_ui()
	if modal == which:
		var p = ui.get(panel_prop)
		p.call("close_" + which)
		return
	# Close any other modal first.
	if modal != "":
		var other = ui.get(_panel_prop_for(modal))
		if other != null:
			other.visible = false
	modal = which
	GameState.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var panel = ui.get(panel_prop)
	if which == "notebook":
		panel.call("open_notebook")
	elif which == "board":
		panel.call("open_board")
	elif which == "map":
		panel.call("open_map")

func _panel_prop_for(which: String) -> String:
	match which:
		"notebook": return "notebook_ui"
		"board": return "board_ui"
		"map": return "map_ui"
	return ""

# --------------------------------- pause ---------------------------------

func toggle_pause() -> void:
	if ending_active or rewinding or dialogue_active:
		return
	GameState.paused = not GameState.paused
	if GameState.paused:
		ui.call("open_pause")
		GameState.input_locked = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		ui.call("close_pause")
		GameState.input_locked = false
		modal = ""
		_update_cursor()
		GameState.save_to_disk()
	AudioManager.play_ui()

func save_game() -> void:
	var ok: bool = GameState.save_to_disk()
	if ok:
		ui.call("toast", "SAVED", "Shift saved. Notebook and memories are kept.", "info")
	else:
		ui.call("toast", "SAVE FAILED", "Could not write the save file.", "alert")

func load_game() -> void:
	if not SaveManager.has_save():
		ui.call("toast", "NO SAVE", "No saved shift found.", "alert")
		return
	if SaveManager.load():
		GameState.paused = false
		GameState.input_locked = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		SceneManager.change_scene("res://scenes/game.tscn")
	else:
		ui.call("toast", "LOAD FAILED", "The save file could not be read.", "alert")

func quit_to_menu() -> void:
	GameState.save_to_disk()
	GameState.paused = false
	GameState.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.stop_all()
	SceneManager.change_scene("res://scenes/main_menu.tscn")

func restart_new_game() -> void:
	GameState.reset_for_new_game(false)
	GameState.paused = false
	GameState.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.stop_all()
	SceneManager.change_scene("res://scenes/game.tscn")

# --------------------------------- zones ---------------------------------

func enter_place(place_id: String) -> void:
	if transitioning or place_id == "":
		return
	var place: Dictionary = GameState.place_def(place_id)
	if place.is_empty():
		return
	transitioning = true
	GameState.input_locked = true
	ui.call("set_prompt", "")
	await ui.call("fade_to", 1.0, 0.22)
	var zone := str(place.get("zone", place_id))
	GameState.current_zone = zone
	world.call("set_zone", zone)
	var sp: Dictionary = world.spawns.get(zone, {"pos": Vector3(8, 0.1, 8), "facing": 0.0})
	player.place_at(sp["pos"], float(sp["facing"]))
	AudioManager.play_sfx("door")
	AudioManager.play_ambient("harbour" if zone == "pump" else "interior")
	if zone == "pump":
		AudioManager.play_music("tension")
	else:
		AudioManager.play_music("explore")
	GameState.record_timeline("Entered " + str(place.get("name", zone)) + ".", "event")
	await ui.call("fade_to", 0.0, 0.28)
	transitioning = false
	GameState.input_locked = false
	GameState.save_to_disk()
	_update_hud()
	_check_pump_rules()

func exit_place() -> void:
	if transitioning:
		return
	var zone := GameState.current_zone
	if zone == "city":
		return
	var place: Dictionary = GameState.place_for_zone(zone)
	if place.is_empty():
		return
	transitioning = true
	GameState.input_locked = true
	ui.call("set_prompt", "")
	await ui.call("fade_to", 1.0, 0.22)
	GameState.current_zone = "city"
	world.call("set_zone", "city")
	var door: Dictionary = place.get("door", {})
	var side: float = float(EXIT_SIDE.get(zone, -1.0))
	var out_pos := Vector3(float(door.get("x", 0)), 0.12, float(door.get("z", 0)) + 2.6 * side)
	player.place_at(out_pos, PI if side < 0.0 else 0.0)
	AudioManager.play_sfx("door")
	AudioManager.play_ambient("rain")
	AudioManager.play_music("explore")
	await ui.call("fade_to", 0.0, 0.28)
	transitioning = false
	GameState.input_locked = false
	GameState.save_to_disk()
	_update_hud()

func _check_pump_rules() -> void:
	if GameState.current_zone != "pump" or ending_active or rewinding:
		return
	if GameState.valid_case() and bool(GameState.flags.get("backupOrdered", false)):
		trigger_ending("A")
		return
	if GameState.time_minutes >= 1170.0 and GameState.time_minutes < 1350.0:
		die_at_pump()

# ------------------------------- vehicles --------------------------------

func enter_vehicle(car: Node3D, _p: Node) -> void:
	if driving_car != null or GameState.current_zone != "city":
		return
	driving_car = car
	car.call("enter", player)
	player.set_driving(true)
	ui.call("set_prompt", "")
	GameState.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	AudioManager.play_ui()
	if bool(ui.get("touch_mode")):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func exit_vehicle(car: Node3D) -> void:
	if driving_car == null:
		return
	driving_car = null
	car.call("exit")
	player.leave_vehicle(car)
	AudioManager.play_ui()
	_update_cursor()

# ------------------------------ loop & endings ---------------------------

func die_at_pump() -> void:
	if rewinding or ending_active:
		return
	rewinding = true
	GameState.input_locked = true
	ui.call("set_prompt", "")
	GameState.discover_memory("m_loop_death")
	AudioManager.play_sfx("rewind")
	AudioManager.play_music("none")
	if player != null and player.get("rig") != null:
		player.get("rig").call("die")
	ui.call("show_rewind", "The chain bites through the dark. Gaku Yashiro was waiting at Pump Station 9.\n\nYou died. The night folds back on itself — 08:00, the same rain, the same desk.\n\nYour notebook and memories cross the gap. Everything you logged as evidence in this loop is gone.", GameState.loop_count + 2)
	AudioManager.play_sfx("rewind")
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = REWIND_SECONDS
	add_child(timer)
	timer.timeout.connect(_on_rewind_timeout)
	timer.start()

func _on_rewind_timeout() -> void:
	if rewinding:
		finish_rewind()

func skip_rewind() -> void:
	if rewinding:
		finish_rewind()

func finish_rewind() -> void:
	if not rewinding:
		return
	rewinding = false
	GameState.rewind()
	GameState.current_zone = "city"
	world.call("set_zone", "city")
	world.call("set_rain", 0.12)
	weather_bucket = -1
	player.set_driving(false)
	player.place_at(Vector3(float(GameState.player_start.get("x", 8)), 0.12, float(GameState.player_start.get("z", 7))), PI)
	AudioManager.play_music("explore")
	AudioManager.play_ambient("rain")
	ui.call("hide_rewind")
	ui.call("set_letterbox", false)
	GameState.input_locked = false
	_update_cursor()
	ui.call("toast", "REWIND COMPLETE", "Loop %d. 08:00. Your notebook and memories survived. Physical evidence from the last loop is gone — but you remember where it was." % GameState.display_loop(), "memory")
	GameState.save_to_disk()
	_update_hud()

func trigger_ending(id: String) -> void:
	if ending_active:
		return
	ending_active = true
	GameState.ending = id
	GameState.ending_reached.emit(id)
	GameState.input_locked = true
	if driving_car != null:
		exit_vehicle(driving_car)
	ui.call("set_prompt", "")
	AudioManager.play_sfx("ending")
	AudioManager.play_music("ending")
	var end: Dictionary = GameState.endings.get(id, {})
	var paragraphs: Array = end.get("paragraphs", [])
	var stats := "LOOP %d   ·   EVIDENCE %d   ·   LINKS %d   ·   CLOCK %s" % [GameState.display_loop(), GameState.discovered_evidence_ids().size(), GameState.links.size(), GameState.clock_label()]
	GameState.record_timeline("ENDING %s — %s" % [id, str(end.get("title", ""))], "event")
	ui.call("set_hud_visible", false)
	ui.call("show_ending", str(end.get("kicker", "ENDING " + id)), str(end.get("title", "The End")), paragraphs, stats)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.save_to_disk()

func ending_text(id: String) -> String:
	var e: Dictionary = GameState.endings.get(id, {})
	return str(e.get("title", "The End"))
