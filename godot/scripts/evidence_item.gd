extends Area3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		pass

func interact(player: Node) -> void:
	var id := str(get_meta("evidence_id", ""))
	if id == "":
		return
	GameState.discover_evidence(id)
	AudioManager.play_ui()
	var game = get_tree().get_first_node_in_group("game")
	if game and game.has_method("show_pickup"):
		game.show_pickup(id)