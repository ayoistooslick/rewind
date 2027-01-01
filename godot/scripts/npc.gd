extends CharacterBody3D

## Named cast member with a time-of-day schedule, a rigged character model,
## proximity look-at and dialogue interaction.

var npc_id := ""
var display_name := ""
var short_name := ""
var role := ""
var schedule: Array = []
var rig: Node3D = null
var active_zone := "city"
var slot_zone := ""
var slot_hidden := true
var slot_activity := ""
var facing := 0.0
var _player: Node3D = null
var _target_facing := 0.0
var _talking := false

func setup(id: String, data: Dictionary, char_def: Dictionary, p_rig: Node3D) -> void:
	npc_id = id
	display_name = str(char_def.get("name", data.get("name", id)))
	short_name = str(char_def.get("shortName", display_name))
	role = str(char_def.get("role", ""))
	schedule = data.get("schedule", [])
	rig = p_rig
	var model := str(char_def.get("model", "Smooth_Male_Casual"))
	var palette: Dictionary = char_def.get("palette", {}) if typeof(char_def.get("palette", {})) == TYPE_DICTIONARY else {}
	if rig != null:
		rig.call("setup", model, palette)
	_update_schedule(GameState.time_minutes, true)

func set_active_zone(zone: String) -> void:
	active_zone = zone
	_apply_visibility()

func _slot_at(minutes: float) -> Dictionary:
	for s in schedule:
		var f := float(s.get("from", 0))
		var t := float(s.get("to", f))
		if minutes >= f and minutes < t:
			return s
	return {}

func _update_schedule(minutes: float, snap: bool = false) -> void:
	var slot := _slot_at(minutes)
	if slot.is_empty():
		slot_hidden = true
		_apply_visibility()
		return
	slot_zone = str(slot.get("zone", "city"))
	slot_hidden = bool(slot.get("hidden", false))
	slot_activity = str(slot.get("activity", ""))
	var target := Vector3(float(slot.get("x", 0)), 0.0, float(slot.get("z", 0)))
	if not _talking:
		if snap:
			global_position = target
		else:
			global_position = global_position.lerp(target, 0.12)
		facing = float(slot.get("facing", 0.0))
		_target_facing = facing
	_apply_visibility()

func _apply_visibility() -> void:
	var show := not slot_hidden and slot_zone == active_zone
	visible = show
	if rig != null and rig.has_method("play_state"):
		if show and not _talking:
			rig.call("play_state", "standing" if not slot_activity.is_empty() else "idle")
	set_physics_process(show or _talking)

func _physics_process(delta: float) -> void:
	if GameState.paused:
		return
	_update_schedule(GameState.time_minutes)
	if not visible:
		return
	if _player == null:
		var g := get_tree().get_first_node_in_group("game")
		if g != null:
			_player = g.get("player")
	# Face the player when close, otherwise keep the scheduled facing.
	var want := facing
	if _player != null and is_instance_valid(_player) and not _talking:
		var to := _player.global_position - global_position
		to.y = 0.0
		if to.length() < 4.5:
			want = atan2(-to.x, -to.z)
	if _talking and _player != null and is_instance_valid(_player):
		var tp := _player.global_position - global_position
		tp.y = 0.0
		if tp.length() > 0.05:
			want = atan2(-tp.x, -tp.z)
	_target_facing = lerp_angle(_target_facing, want, clamp(delta * 4.0, 0.0, 1.0))
	rotation.y = _target_facing
	if rig != null:
		if _player != null and is_instance_valid(_player) and not _talking and visible:
			rig.call("set_look_target", _player)
		else:
			rig.call("clear_look_target")

func begin_talk(player_node: Node3D) -> void:
	_talking = true
	_player = player_node
	visible = true
	if rig != null:
		rig.call("set_look_target", player_node)
		rig.call("force_state", "standing", 0.15)

func end_talk() -> void:
	_talking = false
	if rig != null:
		rig.call("clear_look_target")
		rig.call("force_state", "idle", 0.25)
	_apply_visibility()

func speak_gesture() -> void:
	if rig != null:
		rig.call("force_state", "standing", 0.12)
		rig.call("gesture", "nod")

func listen_pose() -> void:
	if rig != null:
		rig.call("force_state", "idle", 0.18)

func interact(player: Node) -> void:
	begin_talk(player)
	var game = get_tree().get_first_node_in_group("game")
	if game and game.has_method("start_dialogue"):
		game.start_dialogue(npc_id)
