extends CharacterBody3D

## Background resident with a looping route, active window and idle activity.

var rig: Node3D = null
var zone := "city"
var active_zone := "city"
var active_from := 480.0
var active_to := 1440.0
var speed := 1.4
var loop_route := true
var points: Array = []
var waits: Array = []
var activities: Array = []
var index := 0
var wait_left := 0.0
var moving := false
var origin := Vector3.ZERO

func setup(data: Dictionary, p_rig: Node3D, origins: Dictionary) -> void:
	rig = p_rig
	zone = str(data.get("zone", "city"))
	active_from = float(data.get("activeFrom", 480))
	active_to = float(data.get("activeTo", 1440))
	speed = float(data.get("speed", 1.4))
	loop_route = bool(data.get("loop", true))
	origin = Vector3.ZERO
	if zone != "city" and origins.has(zone):
		var o: Dictionary = origins[zone]
		origin = Vector3(float(o.get("x", 0)), 0, float(o.get("z", 0)))
	for r in data.get("route", []):
		var p := Vector3(float(r.get("x", 0)) + origin.x, 0, float(r.get("z", 0)) + origin.z)
		points.append(p)
		waits.append(float(r.get("wait", 0.0)))
		activities.append(str(r.get("activity", "")))
	if rig != null:
		rig.call("setup", str(data.get("model", "Smooth_Male_Casual")), data.get("palette", {}))
	if points.size() > 0:
		global_position = points[0]
		index = 0
		wait_left = waits[0] if waits.size() > 0 else 0.0

func set_active_zone(z: String) -> void:
	active_zone = z
	_apply(time_active())

func time_active() -> bool:
	return GameState.time_minutes >= active_from and GameState.time_minutes < active_to

func _apply(is_on: bool) -> void:
	var show := is_on and zone == active_zone
	visible = show
	set_physics_process(show)

func _physics_process(delta: float) -> void:
	if GameState.paused:
		return
	var on := time_active()
	if not on or zone != active_zone:
		visible = false
		return
	visible = true
	if points.size() == 0:
		return
	if wait_left > 0.0:
		wait_left -= delta
		moving = false
		if rig != null:
			rig.call("play_state", "idle")
		return
	var target: Vector3 = points[index]
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.15:
		if waits.size() > index:
			wait_left = max(0.0, waits[index])
			if wait_left >= 9000.0:
				wait_left = 999999.0
		var next_index := index + 1
		if next_index >= points.size():
			if loop_route:
				next_index = 0
			else:
				next_index = points.size() - 1
		index = next_index
		return
	var dir := to / dist
	global_position += dir * speed * delta
	rotation.y = atan2(-dir.x, -dir.z)
	moving = true
	if rig != null:
		rig.call("play_state", "walk" if speed < 0.4 else ("run" if speed > 2.4 else "walk"))
