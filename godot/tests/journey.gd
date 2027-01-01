extends Node

## End-to-end journey test. It boots the real game scene and drives the actual
## interaction, dialogue, notebook, board, interior, rewind and ending systems.

var failures := 0
var game: Node = null

func _ready() -> void:
	await run()
	print("JOURNEY_DONE failures=", failures)
	get_tree().quit(1 if failures > 0 else 0)

func check(test_name: String, cond: bool) -> void:
	if not cond:
		failures += 1
		print("JOURNEY_FAIL: " + test_name)
	else:
		print("JOURNEY_PASS: " + test_name)

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func spawn_game() -> void:
	if game != null:
		game.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	GameState.reset_for_new_game(false)
	var packed = load("res://scenes/game.tscn")
	game = packed.instantiate()
	add_child(game)
	await wait(1.0)

func teleport(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	game._update_interaction()

func interactable_pos(id: String) -> Vector3:
	for it in game.world.interactables:
		if str(it["id"]) == id:
			return it["pos"]
	return Vector3.ZERO

func run() -> void:
	# ---------------- fresh installation: boot game ----------------
	await spawn_game()
	check("boot_world", game.world.interactables.size() >= 40)
	check("boot_npcs", game.world.npcs.size() == 6)
	check("boot_ambient", game.world.ambient_npcs.size() == 19)
	check("boot_vehicles", game.world.vehicles.size() >= 4)
	check("boot_zone_city", GameState.current_zone == "city" and game.world.city_root.visible)
	check("player_has_real_model", bool(game.player.rig.call("has_real_model")))
	check("npc_has_real_model", bool(game.world.npcs[0].rig.call("has_real_model")))
	check("hud_clock", game.ui.time_label.text.begins_with("08:0"))
	check("audio_music", AudioManager.current_music == "explore")

	# ---------------- walk to HQ door and enter ----------------
	await teleport(interactable_pos("door_hq") + Vector3(0, 0.2, 1.4))
	check("prompt_door", str(game.best_interactable.get("id", "")) == "door_hq")
	game.on_interact_pressed()
	await wait(1.2)
	check("entered_hq", GameState.current_zone == "hq")
	check("hq_visible", (game.world.interior_roots["hq"] as Node3D).visible and not game.world.city_root.visible)
	check("hq_interior_lights", game.world.interior_lights.size() >= 16)

	# ---------------- inspect Kayo's case file ----------------
	var cf = interactable_pos("hq_case_file")
	await teleport(Vector3(cf.x, 0.2, cf.z + 1.0))
	check("prompt_case_file", str(game.best_interactable.get("id", "")) == "hq_case_file")
	game.on_interact_pressed()
	await wait(0.2)
	check("inspect_open", bool(game.ui.inspect_layer.visible))
	game.on_inspect_primary()
	await wait(0.2)
	check("evidence_case_file", bool(GameState.evidence["kayo_case_file"].discovered))
	check("inspect_marks_collected", bool(game.ui.inspect_primary.disabled))
	game.close_inspect()
	await wait(0.2)
	check("inspect_closed", not bool(game.ui.inspect_layer.visible))

	# ---------------- examine wall calendar (memory) ----------------
	var cal = interactable_pos("hq_calendar")
	await teleport(Vector3(cal.x, 0.2, cal.z + 1.0))
	game._update_interaction()
	check("prompt_calendar", str(game.best_interactable.get("id", "")) == "hq_calendar")
	game.on_interact_pressed()
	await wait(0.2)
	game.on_inspect_primary()
	await wait(0.2)
	check("memory_calendar", GameState.archive_memory.has("m_hq_calendar"))
	game.close_inspect()
	await wait(0.2)

	# ---------------- talk to Gaku (cinematic dialogue) ----------------
	var gaku: Node3D = null
	for n in game.world.npcs:
		if str(n.get("npc_id")) == "gaku":
			gaku = n
	check("gaku_in_hq", gaku != null and gaku.visible and str(gaku.get("slot_zone")) == "hq")
	await teleport(gaku.global_position + Vector3(0, 0.2, -1.3))
	check("prompt_gaku", game.best_npc == gaku)
	game.on_interact_pressed()
	await wait(0.3)
	check("dialogue_started", game.dialogue_active)
	check("dialogue_letterbox", float(game.ui.letter_top.offset_bottom) > 1.0)
	check("cine_cam_current", game.cine_cam.current)
	await drive_dialogue("I'll get started.")
	check("dialogue_ended", not game.dialogue_active)
	check("gaku_met", bool(GameState.flags.get("met_gaku", false)))
	check("evidence_gaku_statement", bool(GameState.evidence["gaku_statement"].discovered))
	check("camera_returns", game.player.camera.current)
	# talking again uses loop/conditional hub and ends cleanly
	game.start_dialogue("gaku")
	await wait(0.3)
	await drive_dialogue("That's all for now.")
	check("dialogue_second_visit", not game.dialogue_active)

	# ---------------- notebook ----------------
	game.toggle_notebook()
	await wait(0.3)
	check("notebook_open", bool(game.ui.notebook_ui.visible) and game.modal == "notebook")
	GameState.add_note("Gaku's alibi is precise. Too precise.", "my_notes")
	game.ui.notebook_ui.refresh()
	await wait(0.1)
	check("notebook_note_row", game.ui.notebook_ui.notes_list.get_child_count() >= 1)
	for tab_name in ["My Notes", "People", "Timeline", "Questions", "Pinned Notes"]:
		check("notebook_tab_" + tab_name.replace(" ", "_"), game.ui.notebook_ui.tabs.get_tab_title(_tab_index(tab_name)) == tab_name)
	game.ui.notebook_ui.close_notebook()
	await wait(0.2)
	check("notebook_closed", not bool(game.ui.notebook_ui.visible) and game.modal == "")

	# ---------------- evidence board ----------------
	game.toggle_board()
	await wait(0.3)
	check("board_open", bool(game.ui.board_ui.visible) and game.modal == "board")
	game.ui.board_ui._on_evidence_clicked("gaku_statement")
	game.ui.board_ui._on_evidence_clicked("kayo_case_file")
	game.ui.board_ui._compare_selected()
	await wait(0.2)
	check("board_no_false_link", game.ui.board_ui.result_text.begins_with("No clear connection"))
	check("board_no_false_link_state", GameState.links.is_empty() and GameState.suspect == "")
	game.ui.board_ui._clear_selection()
	# discover access log to test contradiction through the board
	GameState.discover_evidence("access_log")
	game.ui.board_ui.refresh()
	game.ui.board_ui._on_evidence_clicked("gaku_statement")
	game.ui.board_ui._on_evidence_clicked("access_log")
	game.ui.board_ui._compare_selected()
	await wait(0.2)
	check("board_contradiction", game.ui.board_ui.result_relation == "contradicts" and GameState.links.has("l_alibi_annex"))
	check("board_links_shown", game.ui.board_ui.links_list.get_child_count() >= 1)
	game.ui.board_ui.refresh()
	game.ui.board_ui.close_board()
	await wait(0.2)
	check("board_closed", game.modal == "")

	# ---------------- map ----------------
	game.toggle_map()
	await wait(0.3)
	check("map_open", bool(game.ui.map_ui.visible))
	game.ui.map_ui.close_map()
	await wait(0.2)
	check("map_closed", game.modal == "")

	# ---------------- pause / save ----------------
	game.toggle_pause()
	await wait(0.2)
	check("pause_open", GameState.paused and bool(game.ui.pause_panel.visible))
	game.save_game()
	check("save_written", SaveManager.has_save())
	game.toggle_pause()
	await wait(0.2)
	check("pause_closed", not GameState.paused)

	# ---------------- leave HQ ----------------
	await teleport(interactable_pos("exit_hq") + Vector3(0, 0.2, -0.4))
	check("prompt_exit", str(game.best_interactable.get("id", "")) == "exit_hq")
	game.on_interact_pressed()
	await wait(1.2)
	check("back_in_city", GameState.current_zone == "city" and game.world.city_root.visible)
	check("exit_outside_door", game.player.global_position.z < 17.3)

	# ---------------- enter Records Annex and photograph register ----------------
	await teleport(interactable_pos("door_annex") + Vector3(0, 0.2, 1.4))
	game._update_interaction()
	game.on_interact_pressed()
	await wait(1.2)
	check("entered_annex", GameState.current_zone == "annex")
	var reg = interactable_pos("annex_archive_request")
	await teleport(Vector3(reg.x, 0.2, reg.z + 0.7))
	check("prompt_archive_request", str(game.best_interactable.get("id", "")) == "annex_archive_request")
	game.on_interact_pressed()
	await wait(0.2)
	check("annex_inspect_open", bool(game.ui.inspect_layer.visible))
	game.on_inspect_primary()
	await wait(0.2)
	game.close_inspect()
	await wait(0.2)
	check("annex_archive_request_logged", bool(GameState.evidence["archive_request"].discovered))
	# the night register can still be reviewed
	var reg2 = interactable_pos("annex_access_log")
	await teleport(Vector3(reg2.x - 0.9, 0.2, reg2.z - 0.9))
	check("prompt_register", str(game.best_interactable.get("id", "")) == "annex_access_log")

	# ---------------- true ending at Pump Station 9 ----------------
	await teleport(interactable_pos("exit_annex") + Vector3(0, 0.2, -0.4))
	check("prompt_exit_annex", str(game.best_interactable.get("id", "")) == "exit_annex")
	game.on_interact_pressed()
	await wait(1.2)
	check("left_annex", GameState.current_zone == "city")
	# Build a supported case through real state operations, then walk into the pump station.
	for id in ["kayo_diary", "triage_record", "van_photo", "sachiko_statement", "pump_station_photo", "pump_holding_evidence"]:
		GameState.discover_evidence(id)
	GameState.set_suspect("gaku")
	var c1 = GameState.compare("gaku_statement", "access_log")
	var c2 = GameState.compare("kayo_diary", "triage_record")
	var c3 = GameState.compare("van_photo", "sachiko_statement")
	check("journey_links_found", bool(c1.get("has_rule")) and bool(c2.get("has_rule")) and bool(c3.get("has_rule")))
	check("journey_case_valid", GameState.valid_case())
	GameState.transmit_case()
	GameState.request_backup()
	GameState.time_minutes = 1150.0
	await teleport(interactable_pos("door_pump") + Vector3(0, 0.2, 1.4))
	game._update_interaction()
	check("prompt_pump_door", str(game.best_interactable.get("id", "")) == "door_pump")
	game.on_interact_pressed()
	await wait(1.4)
	check("pump_ending_started", game.ending_active)
	check("ending_a", GameState.ending == "A")
	check("ending_a_panel", bool(game.ui.ending_panel.visible))
	check("ending_a_title", game.ui.ending_title.text == str(GameState.endings["A"]["title"]))
	check("ending_a_paragraphs", game.ui.ending_paragraphs.get_child_count() == (GameState.endings["A"]["paragraphs"] as Array).size())
	await wait(0.2)

	# ---------------- death, rewind and persistent notes ----------------
	await spawn_game()
	GameState.add_note("Remember: the pump room gate needs proof and backup.", "my_notes")
	GameState.discover_evidence("kayo_case_file")
	GameState.time_minutes = 1200.0
	await teleport(interactable_pos("door_pump") + Vector3(0, 0.2, 1.4))
	game._update_interaction()
	game.on_interact_pressed()
	await wait(1.3)
	check("death_rewind_shown", game.rewinding and bool(game.ui.rewind_panel.visible))
	check("death_memory", GameState.archive_memory.has("m_loop_death"))
	game.skip_rewind()
	await wait(0.4)
	check("rewind_finished", not game.rewinding and not game.ending_active)
	check("rewind_loop_two", GameState.display_loop() == 2)
	check("rewind_time_reset", GameState.time_minutes < 485.0)
	check("rewind_evidence_cleared", GameState.discovered_evidence_ids().size() == 0)
	check("rewind_notes_kept", GameState.notebook["my_notes"].size() == 1)
	check("rewind_in_city", GameState.current_zone == "city" and game.world.city_root.visible)
	check("rewind_panel_hidden", not bool(game.ui.rewind_panel.visible))

	# ---------------- deadline failure -> frame-up ending ----------------
	await spawn_game()
	GameState.time_minutes = GameState.deadline_minutes - 2.0
	await wait(1.0)
	check("deadline_ending", game.ending_active and GameState.ending == "B")
	check("deadline_panel", bool(game.ui.ending_panel.visible))
	check("deadline_title", game.ui.ending_title.text == str(GameState.endings["B"]["title"]))

	# ---------------- unsupported accusation -> partial truth ----------------
	await spawn_game()
	GameState.record_timeline("test", "event")
	GameState.set_suspect("gaku")
	game.trigger_ending("C")
	await wait(0.2)
	check("ending_c", GameState.ending == "C" and game.ui.ending_title.text == str(GameState.endings["C"]["title"]))

	# ---------------- continue from save ----------------
	GameState.reset_for_new_game(false)
	GameState.add_note("Saved across restart", "my_notes")
	GameState.discover_evidence("gaku_statement")
	GameState.set_suspect("gaku")
	GameState.save_to_disk()
	await spawn_game_continue()
	check("continue_loaded", GameState.discovered_evidence_ids().size() == 1 and GameState.suspect == "gaku")
	check("continue_note_kept", GameState.notebook["my_notes"].size() == 1)
	if game != null:
		game.queue_free()
		await get_tree().process_frame

func spawn_game_continue() -> void:
	if game != null:
		game.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	check("continue_load_ok", GameState.load_from_disk())
	var packed = load("res://scenes/game.tscn")
	game = packed.instantiate()
	add_child(game)
	await wait(1.0)

func _tab_index(title: String) -> int:
	for i in range(game.ui.notebook_ui.tabs.get_tab_count()):
		if game.ui.notebook_ui.tabs.get_tab_title(i) == title:
			return i
	return -1

func drive_dialogue(preferred_choice: String) -> void:
	var guard := 0
	while game.dialogue_active and guard < 60:
		guard += 1
		if bool(game.ui.get("revealing")):
			game.ui.finish_reveal()
			await get_tree().process_frame
			continue
		if game.dialogue_choices.size() > 0:
			var pick := -1
			for i in range(game.dialogue_choices.size()):
				if preferred_choice in str(game.dialogue_choices[i].get("text", "")):
					pick = i
			if pick < 0:
				pick = game.dialogue_choices.size() - 1
			game.on_dialogue_choice(pick)
		else:
			game.on_dialogue_advance()
		await wait(0.05)
