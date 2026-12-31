extends Control

var loading := false

func _ready() -> void:
	$Buttons/NewGame.pressed.connect(_on_new_game)
	$Buttons/Continue.pressed.connect(_on_continue)
	$Buttons/Settings.pressed.connect(_on_settings)
	$Buttons/Quit.pressed.connect(_on_quit)
	$Buttons/Continue.disabled = not SaveManager.has_save()

func _on_new_game() -> void:
	if loading:
		return
	loading = true
	$Buttons/NewGame.text = "Loading..."
	GameState.reset_for_new_game(false)
	SceneManager.change_scene("res://scenes/game.tscn")

func _on_continue() -> void:
	if loading:
		return
	if not SaveManager.load():
		return
	loading = true
	$Buttons/Continue.text = "Loading..."
	SceneManager.change_scene("res://scenes/game.tscn")

func _on_settings() -> void:
	pass

func _on_quit() -> void:
	get_tree().quit()