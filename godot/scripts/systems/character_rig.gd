extends Node3D

## Character presentation controller for the Quaternius "Smooth" rigged GLBs.
## It loads a real skinned character, remaps its palette, runs a small animation
## state machine (idle/stand/walk/run/sit/gesture/death) and adds procedural
## head look-at plus short gestures (nod, reach) on top of the skeletal clips.

const MODEL_SCALE := 0.37
const MODEL_DIR := "res://assets/models/"

const CLIP_ALIASES := {
	"idle": ["Idle", "Standing"],
	"standing": ["Standing", "Idle"],
	"walk": ["Walk"],
	"run": ["Run"],
	"sit": ["Sitting"],
	"jump": ["Jump", "RunningJump"],
	"clap": ["Clapping"],
	"death": ["Death"],
	"punch": ["Punch"],
}

var model_id := ""
var rig: Node3D = null
var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var mesh_instance: MeshInstance3D = null
var clip_map: Dictionary = {}
var state := "idle"
var lock_state := false
var is_ready := false
var _look_target: Node3D = null
var _look_weight := 0.0
var _look_blend := 0.0
var _gesture_t := 0.0
var _gesture_kind := ""
var _bone_head := -1
var _bone_neck := -1
var _bone_torso := -1
var _bone_arm_r := -1
var _rest_head: Quaternion
var _rest_torso: Quaternion
var _rest_arm_r: Quaternion
var _model_loaded := false

func setup(p_model_id: String, palette: Dictionary = {}) -> void:
	model_id = p_model_id
	var path := MODEL_DIR + model_id + ".glb"
	if not ResourceLoader.exists(path):
		_build_fallback()
		return
	var packed = load(path)
	if packed == null or not (packed is PackedScene):
		_build_fallback()
		return
	rig = packed.instantiate()
	rig.scale = Vector3(MODEL_SCALE, MODEL_SCALE, MODEL_SCALE)
	# Quaternius Smooth models face +Z; Godot characters face -Z.
	rig.rotation.y = PI
	add_child(rig)
	skeleton = _find_node(rig, "Skeleton3D") as Skeleton3D
	anim_player = _find_node(rig, "AnimationPlayer") as AnimationPlayer
	mesh_instance = _find_node(rig, "MeshInstance3D") as MeshInstance3D
	_model_loaded = rig != null and anim_player != null
	if rig != null:
		_apply_palette(palette)
	if skeleton != null:
		_bone_head = skeleton.find_bone("Head")
		_bone_neck = skeleton.find_bone("Neck")
		_bone_torso = skeleton.find_bone("Torso")
		_bone_arm_r = skeleton.find_bone("UpperArm.R")
		if _bone_torso >= 0:
			_rest_torso = skeleton.get_bone_rest(_bone_torso).basis.get_rotation_quaternion()
		if _bone_head >= 0:
			_rest_head = skeleton.get_bone_rest(_bone_head).basis.get_rotation_quaternion()
		if _bone_arm_r >= 0:
			_rest_arm_r = skeleton.get_bone_rest(_bone_arm_r).basis.get_rotation_quaternion()
	if anim_player != null:
		_prepare_clips()
	is_ready = true
	play_state("idle")

func _find_node(root: Node, type_name: String) -> Node:
	if root.get_class() == type_name or (root is Skeleton3D and type_name == "Skeleton3D") or (root is MeshInstance3D and type_name == "MeshInstance3D"):
		return root
	for c in root.get_children():
		var r := _find_node(c, type_name)
		if r != null:
			return r
	return null

func _prepare_clips() -> void:
	var names := anim_player.get_animation_list()
	for state_name in CLIP_ALIASES.keys():
		for wanted in CLIP_ALIASES[state_name]:
			var found := ""
			for n in names:
				if str(n).ends_with("_" + wanted) or str(n) == wanted or str(n).ends_with(wanted):
					found = str(n)
					break
			if found != "":
				clip_map[state_name] = found
				break
	var loops := ["idle", "standing", "walk", "run", "sit"]
	for st in clip_map.keys():
		var anim: Animation = anim_player.get_animation(clip_map[st])
		if anim == null:
			continue
		if loops.has(st):
			anim.loop_mode = Animation.LOOP_LINEAR
		# Remove root motion so the body controller owns the movement.
		for ti in range(anim.get_track_count()):
			var path := str(anim.track_get_path(ti))
			if path.ends_with(":Body") and anim.track_get_type(ti) == Animation.TYPE_POSITION_3D:
				anim.track_set_enabled(ti, false)

func _apply_palette(palette: Dictionary) -> void:
	if mesh_instance == null or mesh_instance.mesh == null:
		return
	var mesh := mesh_instance.mesh
	var count := mesh.get_surface_count()
	for s in range(count):
		var mat = mesh.surface_get_material(s)
		if mat == null or not (mat is StandardMaterial3D):
			continue
		var mat_name := str(mat.resource_name)
		if palette.has(mat_name):
			var dup: StandardMaterial3D = mat.duplicate()
			dup.albedo_color = Color(str(palette[mat_name]))
			mesh_instance.set_surface_override_material(s, dup)
		else:
			mesh_instance.set_surface_override_material(s, mat)

func _build_fallback() -> void:
	# Should only happen if the asset fetch step was skipped.
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.32
	capsule.height = 1.75
	body.mesh = capsule
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.45, 0.5)
	body.material_override = m
	body.position.y = 0.875
	add_child(body)
	model_id = "fallback"
	is_ready = true

func has_real_model() -> bool:
	return _model_loaded

func play_state(new_state: String, blend: float = 0.22) -> void:
	if lock_state:
		return
	state = new_state
	_play(new_state, blend)

func force_state(new_state: String, blend: float = 0.18) -> void:
	lock_state = false
	play_state(new_state, blend)

func _play(clip_state: String, blend: float) -> void:
	if anim_player == null or not clip_map.has(clip_state):
		return
	var clip: String = clip_map[clip_state]
	if anim_player.current_animation == clip and anim_player.is_playing():
		return
	anim_player.play(clip, blend)
	if clip_state == "standing":
		anim_player.seek(0.0, true)

func set_look_target(target: Node3D, weight: float = 1.0) -> void:
	_look_target = target
	_look_weight = weight

func clear_look_target() -> void:
	_look_weight = 0.0

func gesture(kind: String) -> void:
	_gesture_kind = kind
	_gesture_t = 0.55 if kind == "nod" else 0.5

func _process(delta: float) -> void:
	if skeleton == null:
		return
	_update_look(delta)
	_update_gesture(delta)

func _update_look(delta: float) -> void:
	var want := 0.0
	if _look_target != null and _look_weight > 0.0 and is_instance_valid(_look_target):
		want = _look_weight
	_look_blend = move_toward(_look_blend, want, delta * 4.0)
	if _bone_head < 0:
		return
	var yaw := 0.0
	var pitch := 0.0
	if _look_target != null and is_instance_valid(_look_target) and _look_blend > 0.01:
		var to := _look_target.global_position - global_position
		var local := global_transform.basis.inverse() * to
		if local.length() > 0.15:
			yaw = clamp(atan2(local.x, -local.z), -0.9, 0.9) * _look_blend
			pitch = clamp(-atan2(local.y - 1.45, Vector2(local.x, local.z).length()), -0.5, 0.5) * _look_blend
	var q_yaw := Quaternion(Vector3.UP, yaw * 0.45)
	var q_pitch := Quaternion(Vector3.RIGHT, pitch * 0.45)
	skeleton.set_bone_pose_rotation(_bone_head, skeleton.get_bone_rest(_bone_head).basis.get_rotation_quaternion() * q_yaw * q_pitch)
	if _bone_torso >= 0:
		skeleton.set_bone_pose_rotation(_bone_torso, _rest_torso * Quaternion(Vector3.UP, yaw * 0.25))

func _update_gesture(delta: float) -> void:
	if _gesture_t <= 0.0:
		return
	_gesture_t = max(0.0, _gesture_t - delta)
	var k: float = clamp(_gesture_t / 0.5, 0.0, 1.0)
	var bump := sin(PI * k)
	if _gesture_kind == "nod":
		if _bone_head >= 0:
			var q := _rest_head * Quaternion(Vector3.RIGHT, -0.32 * bump)
			skeleton.set_bone_pose_rotation(_bone_head, q)
	elif _gesture_kind == "reach":
		if _bone_arm_r >= 0 and _bone_torso >= 0:
			skeleton.set_bone_pose_rotation(_bone_arm_r, _rest_arm_r * Quaternion(Vector3.RIGHT, -1.25 * bump))
	if _gesture_t <= 0.0:
		_gesture_kind = ""

func die() -> void:
	force_state("death", 0.1)
