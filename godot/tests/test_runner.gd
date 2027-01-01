extends Node

## Automated logic tests for the REWIND investigation systems.

var failures := 0

func _ready() -> void:
	run_tests()
	print("TESTS_DONE failures=", failures)
	get_tree().quit(1 if failures > 0 else 0)

func check(test_name: String, cond: bool) -> void:
	if not cond:
		failures += 1
		print("TEST_FAIL: " + test_name)
	else:
		print("TEST_PASS: " + test_name)

func run_tests() -> void:
	# --- data integrity ---
	check("evidence_loaded", GameState.evidence.size() == 18)
	check("characters_loaded", GameState.characters.size() == 8)
	check("endings_loaded", GameState.endings.size() == 3)
	check("dialogue_trees_loaded", DialogueManager.trees.size() == 6)
	check("places_loaded", GameState.places.size() == 8)
	check("districts_loaded", GameState.districts.size() == 5)
	check("link_rules_loaded", GameState.link_rules.size() == 13)
	var real_seconds := (GameState.deadline_minutes - GameState.start_minutes) / GameState.minutes_per_second
	check("deadline_is_ten_real_minutes", abs(real_seconds - 600.0) < 0.01)
	# dialogue references valid
	var bad_refs := 0
	var bad_effects := 0
	for tree_id in DialogueManager.trees.keys():
		var nodes: Dictionary = DialogueManager.trees[tree_id].get("nodes", {})
		for nid in nodes.keys():
			var node: Dictionary = nodes[nid]
			if node.has("next") and str(node["next"]) != "end" and not nodes.has(str(node["next"])):
				bad_refs += 1
			for ch in node.get("choices", []):
				if not nodes.has(str(ch.get("next", ""))) and str(ch.get("next", "")) != "end":
					bad_refs += 1
			var eff = node.get("effect", null)
			if typeof(eff) == TYPE_DICTIONARY:
				for eid in eff.get("evidence", []):
					if not GameState.evidence.has(str(eid)):
						bad_effects += 1
				for mid in eff.get("memory", []):
					if not GameState.memories.has(str(mid)):
						bad_effects += 1
	check("dialogue_refs_valid", bad_refs == 0)
	check("dialogue_effects_valid", bad_effects == 0)
	# link rules reference real evidence
	var bad_links := 0
	for r in GameState.link_rules:
		if not GameState.evidence.has(str(r.get("a", ""))) or not GameState.evidence.has(str(r.get("b", ""))):
			bad_links += 1
	check("link_rules_valid", bad_links == 0)
	# every evidence item is obtainable through dialogue or an inspect point
	var obtainable := {}
	for tree_id in DialogueManager.trees.keys():
		for nid in DialogueManager.trees[tree_id].get("nodes", {}).keys():
			var eff = DialogueManager.trees[tree_id]["nodes"][nid].get("effect", null)
			if typeof(eff) == TYPE_DICTIONARY:
				for eid in eff.get("evidence", []):
					obtainable[str(eid)] = true
	for ins in ["kayo_case_file", "kayo_diary", "kayo_calendar", "harborlight_clipping", "triage_record", "access_log", "archive_request", "harborlight_receipt", "pump_holding_evidence"]:
		obtainable[ins] = true
	var missing_ev := []
	for eid in GameState.evidence.keys():
		if not obtainable.has(eid):
			missing_ev.append(eid)
	check("all_evidence_obtainable", missing_ev.is_empty())

	# --- fresh new game ---
	GameState.reset_for_new_game(false)
	check("new_game_time", abs(GameState.time_minutes - 480.0) < 0.01)
	check("new_game_no_evidence", GameState.discovered_evidence_ids().size() == 0)
	check("new_game_loop_one", GameState.display_loop() == 1)
	check("new_game_no_notes", GameState.notebook.get("my_notes", []).size() == 0)
	check("new_game_no_links", GameState.links.size() == 0)

	# --- notebook persistence ---
	GameState.add_note("Gaku says he was at Transit all night.", "my_notes")
	GameState.add_person_note("gaku", "Keeps repeating the exact times.")
	GameState.add_question("Why did Gaku sign the Annex register at 21:31?")
	GameState.pin_note("Check the Annex register first.")
	GameState.discover_memory("m_airi_trust")
	check("note_added", GameState.notebook["my_notes"].size() == 1)
	check("person_note_added", (GameState.notebook["people"].get("gaku", []) as Array).size() == 1)
	check("question_added", GameState.notebook["questions"].size() == 1)
	check("pinned_note_added", GameState.notebook["pinned_notes"].size() == 1)

	# --- links and contradictions ---
	GameState.discover_evidence("gaku_statement")
	GameState.discover_evidence("access_log")
	var cmp = GameState.compare("gaku_statement", "access_log")
	check("contradiction_found", bool(cmp["has_rule"]) and str(cmp["relation"]) == "contradicts" and bool(cmp["is_new"]))
	check("contradiction_not_new_twice", not bool(GameState.compare("access_log", "gaku_statement")["is_new"]))
	GameState.discover_evidence("kayo_diary")
	GameState.discover_evidence("harborlight_clipping")
	var none = GameState.compare("kayo_diary", "harborlight_clipping")
	check("no_unsupported_link", not bool(none["has_rule"]))
	check("links_count", GameState.links.size() == 1)

	# --- loop rewind: notes and memories survive, evidence resets ---
	GameState.record_timeline("test event", "event")
	GameState.rewind()
	check("loop_increment", GameState.loop_count == 1 and GameState.display_loop() == 2)
	check("loop_time_reset", abs(GameState.time_minutes - 480.0) < 0.01)
	check("loop_notes_persist", GameState.notebook["my_notes"].size() == 1)
	check("loop_questions_persist", GameState.notebook["questions"].size() == 1)
	check("loop_pinned_persist", GameState.notebook["pinned_notes"].size() == 1)
	check("loop_memory_persists", GameState.archive_memory.has("m_airi_trust") and GameState.archive_memory.has("m_access_log"))
	check("loop_evidence_resets", GameState.discovered_evidence_ids().size() == 0)
	check("loop_links_reset", GameState.links.size() == 0)
	check("loop_timeline_persists", GameState.notebook["timeline"].size() >= 3)
	# dialogue is loop aware
	var ctx1 = GameState.build_dialogue_context()
	var gaku_tree = DialogueManager.get_dialogue_tree("gaku", ctx1)
	check("loop_dialogue_start", str(gaku_tree["start"]) == "loop_intro_1")

	# --- full case build ---
	GameState.reset_for_new_game(false)
	GameState.set_suspect("gaku")
	for id in ["gaku_statement", "access_log", "transit_garage_log", "kayo_diary", "triage_record", "van_photo", "sachiko_statement", "pump_station_photo", "pump_holding_evidence", "archive_request", "harborlight_receipt"]:
		GameState.discover_evidence(id)
	check("evidence_eleven", GameState.discovered_evidence_ids().size() == 11)
	check("invalid_without_links", not GameState.valid_case())
	GameState.compare("gaku_statement", "access_log")        # contradicts, records
	check("after_one_link_invalid", not GameState.valid_case())
	GameState.compare("kayo_diary", "triage_record")         # medical
	check("after_two_links_invalid", not GameState.valid_case())
	GameState.compare("van_photo", "sachiko_statement")      # residential
	var chk = GameState.case_checklist()
	check("case_checklist_core", int(chk["core_links"]) >= 3 and int(chk["sources"]) >= 3 and int(chk["contradictions"]) >= 1 and bool(chk["has_pump"]))
	check("valid_case_ready", GameState.valid_case())
	check("not_resolved_without_transmit", GameState.transmit_case() == "accepted")
	check("case_transmitted_flag", bool(GameState.flags.get("caseTransmitted", false)))
	check("backup_requested", GameState.request_backup())
	check("backup_only_once", not GameState.request_backup())
	check("ending_a_ready", GameState.evaluate_ending() == "A")

	# --- save / load round trip (links, notes, memories, flags) ---
	GameState.record_timeline("Custom note survives save", "note")
	check("save_ok", GameState.save_to_disk("testslot"))
	var saved_loop := GameState.loop_count
	var saved_time := GameState.time_minutes
	GameState.reset_for_new_game(false)
	check("save_load_ok", GameState.load_from_disk("testslot"))
	check("save_links_restored", GameState.discovered_rules().size() >= 3)
	check("save_valid_case_restored", GameState.valid_case())
	check("save_backup_flag_restored", bool(GameState.flags.get("backupOrdered", false)))
	check("save_suspect_restored", GameState.suspect == "gaku")
	check("save_loop_restored", GameState.loop_count == saved_loop)
	check("save_time_restored", abs(GameState.time_minutes - saved_time) < 0.01)
	# notebook archived to disk survives even a fresh state load
	GameState.reset_for_new_game(false)
	GameState.add_note("Survives restart", "my_notes")
	GameState.save_to_disk("testslot")
	GameState.notebook = {"my_notes": [], "people": {}, "timeline": [], "questions": [], "pinned": [], "pinned_notes": []}
	GameState.load_from_disk("testslot")
	var found := false
	for n in GameState.notebook["my_notes"]:
		if str(n.get("text", "")) == "Survives restart":
			found = true
	check("notebook_archive_merge", found)

	# --- compromised case and alternate endings ---
	GameState.reset_for_new_game(false)
	GameState.set_suspect("gaku")
	GameState.set_flag("gave_case_to_gaku", true)
	check("compromised_blocks_valid", not GameState.valid_case())
	check("compromised_blocks_transmit", GameState.transmit_case() == "")
	GameState.reset_for_new_game(false)
	GameState.set_suspect("gaku")
	for id in ["kayo_case_file", "gaku_statement"]:
		GameState.discover_evidence(id)
	check("unsupported_gaku_is_partial_truth", GameState.transmit_case() == "C")
	GameState.reset_for_new_game(false)
	GameState.set_suspect("kenya")
	check("unsupported_other_is_frame_up", GameState.transmit_case() == "B")
	GameState.reset_for_new_game(false)
	GameState.time_minutes = GameState.deadline_minutes
	check("deadline_forces_ending", GameState.evaluate_ending() == "B")
	GameState.reset_for_new_game(false)
	GameState.set_suspect("gaku")
	GameState.time_minutes = GameState.deadline_minutes
	check("deadline_c_without_proof", GameState.evaluate_ending() == "B")

	# --- dialogue conditions evaluate ---
	var ctx = GameState.build_dialogue_context()
	check("cond_eval_flag", DialogueManager.eval_cond("!ctx.flags.get(\"foo\", false)", ctx) == true)
	check("cond_eval_has_ev", DialogueManager.eval_cond("has_ev(ctx, [\"access_log\"])", ctx) == false)
	GameState.discover_evidence("access_log")
	ctx = GameState.build_dialogue_context()
	check("cond_eval_has_ev_true", DialogueManager.eval_cond("has_ev(ctx, [\"access_log\"])", ctx) == true)
	check("cond_eval_memory", DialogueManager.eval_cond("has_mem(ctx, [\"m_access_log\"])", ctx) == true)
	check("cond_eval_trust", DialogueManager.eval_cond("trust_val(ctx, \"airi\") < 0", ctx) == false)
