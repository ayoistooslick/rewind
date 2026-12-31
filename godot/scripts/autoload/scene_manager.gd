extends Node

var current_scene: Node = null
var loading_scene := false

func _ready() -> void:
	current_scene = get_tree().current_scene

func change_scene(path: String, lock_input: bool = true) -> void:
	if loading_scene:
		return
	loading_scene = true
	GameState.loading = true
	GameState.input_locked = lock_input
	GameState.emit_signal("loading_changed", true)
	var packed := load(path)
	if packed == null:
		loading_scene = false
		GameState.loading = false
		GameState.input_locked = false
		GameState.emit_signal("loading_changed", false)
		return
	get_tree().change_scene_to_packed(packed)
	await get_tree().process_frame
	current_scene = get_tree().current_scene
	loading_scene = false
	GameState.loading = false
	GameState.input_locked = false
	GameState.emit_signal("loading_changed", false)