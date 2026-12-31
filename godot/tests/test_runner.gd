extends Node

var failures := 0

func _ready() -> void:
	run_tests()
	print("TESTS_DONE failures=", failures)
	get_tree().quit(1 if failures > 0 else 0)

func check(name: String, cond: bool) -> void:
	if not cond:
		failures += 1
		push_error("TEST_FAIL: " + name)
	else:
		print("TEST_PASS: " + name)

func run_tests() -> void:
	check("evidence_loaded", GameState.evidence.size() == 18)
	check("characters_loaded", GameState.characters.size() == 8)
	check("endings_loaded", GameState.endings.size() == 3)
	check("dialogue_loaded", DialogueManager.trees.size() == 6)

	GameState.reset_for_new_game(false)
	check("new_game_evidence_none", GameState.discovered_evidence_ids().size() == 0)
	GameState.add_note("hello", "my_notes")
	check("note_added", GameState.notebook.my_notes.size() == 1)

	# discover required evidence
	for id in ["access_log","van_photo","van_signout","triage_record","pump_holding_evidence"]:
		GameState.discover_evidence(id)
	check("required_discovered", GameState.can_accuse())
	GameState.set_flag("accused_gaku", true)
	check("ending_a", GameState.evaluate_ending() == "A")

	# loop persistence
	var note_count = GameState.notebook.my_notes.size()
	GameState.reset_loop()
	check("loop_increment", GameState.loop_count == 1)
	check("notes_persist", GameState.notebook.my_notes.size() == note_count)
	check("evidence_persist", GameState.discovered_evidence_ids().size() >= 5)

	# save/load
	GameState.save_to_disk("testslot")
	var ok = GameState.load_from_disk("testslot")
	check("save_load", ok)

	# dialogue cond
	var ctx = GameState.build_dialogue_context()
	check("cond_eval", DialogueManager.eval_cond("not ctx.flags.get(\"foo\", false)", ctx) == true)

	# ending B on deadline
	GameState.reset_for_new_game(false)
	GameState.time_minutes = GameState.deadline_minutes
	check("ending_b", GameState.evaluate_ending() == "B")