extends Node3D

## Background traffic car that drives back and forth along a road lane.

var from_pos := Vector3.ZERO
var to_pos := Vector3.ZERO
var speed := 9.0
var t := 0.0
var dir := 1.0
var length := 1.0

func setup(p_from: Vector3, p_to: Vector3, p_speed: float) -> void:
	from_pos = p_from
	to_pos = p_to
	speed = p_speed
	length = from_pos.distance_to(to_pos)
	var d := (to_pos - from_pos).normalized()
	rotation.y = atan2(-d.x, -d.z)
	position = from_pos

func _physics_process(delta: float) -> void:
	if GameState.paused or length <= 0.01 or not is_visible_in_tree():
		return
	t += delta * speed * dir / length
	if t > 1.0:
		t = 1.0
		dir = -1.0
		_face_from_dir(from_pos - to_pos)
	elif t < 0.0:
		t = 0.0
		dir = 1.0
		_face_from_dir(to_pos - from_pos)
	position = from_pos.lerp(to_pos, clamp(t, 0.0, 1.0))

func _face_from_dir(d: Vector3) -> void:
	if d.length() > 0.01:
		rotation.y = atan2(-d.x, -d.z)
