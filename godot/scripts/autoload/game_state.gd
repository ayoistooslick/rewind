extends Node

const SAVE_VERSION := 1
const GAME_DATA_PARTS := 9
const GAME_DATA_PLAIN := "res://data/game_data.json"

var data: Dictionary = {}
var started := false
var paused := false
var loop_count := 0
var time_minutes := 0.0
var deadline_minutes := 0.0
var start_minutes := 0.0
var minutes_per_second := 1.0
var current_zone := "hq"
var current_district := "central"

var evidence: Dictionary = {}
var memories: Dictionary = {}
var flags: Dictionary = {}
var trust: Dictionary = {}
var notes: Array[String] = []
var pinned_notes: Array[String] = []
var notebook: Dictionary = {
	"my_notes": [],
	"people": [],
	"timeline": [],
	"questions": [],
	"pinned": [],
}
var suspect := ""
var accusation_ready := false
var ending := ""
var player_position := Vector3.ZERO
var player_rotation := 0.0

var evidence_order: Array = []
var link_rules: Array = []
var characters: Dictionary = {}
var suspects: Array = []
var main_npcs: Array = []
var ambient_npcs: Array = []
var time_events: Array = []
var leads: Array = []
var endings: Dictionary = {}
var districts: Array = []
var places: Array = []
var interior_origins: Dictionary = {}
var player_start: Dictionary = {}

var dialogue_context: Dictionary = {}
var active_dialogue: Dictionary = {}
var loading := false
var input_locked := false
var quality_profile := "high"

signal state_changed
signal evidence_changed(id: String)
signal memory_added(id: String)
signal time_changed(minutes: float)
signal loop_reset
signal ending_reached(id: String)
signal loading_changed(value: bool)

func _ready() -> void:
	load_game_data()
	reset_for_new_game(false)

func _read_game_data_text() -> String:
	var text := ""
	var packed := PackedByteArray()
	for i in range(GAME_DATA_PARTS):
		var part_path := "res://data/game_data.part%02d.dat" % i
		if FileAccess.file_exists(part_path):
			var pf := FileAccess.open(part_path, FileAccess.READ)
			if pf != null:
				packed.append_array(pf.get_buffer(pf.get_length()))
				pf.close()
	if packed.size() > 0:
		var unpacked: PackedByteArray = packed.decompress_dynamic(4 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
		if unpacked.size() > 0:
			text = unpacked.get_string_from_utf8()
	if text.strip_edges() == "" and FileAccess.file_exists(GAME_DATA_PLAIN):
		var f2 := FileAccess.open(GAME_DATA_PLAIN, FileAccess.READ)
		if f2 != null:
			text = f2.get_as_text()
			f2.close()
	return text.replace("\n", "").replace("\r", "")

func load_game_data() -> void:
	var text := _read_game_data_text()
	if text.strip_edges() == "":
		push_error("Missing game data")
		return
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid game data")
		return
	data = parsed
	evidence_order = data.get("evidenceOrder", [])
	link_rules = data.get("linkRules", [])
	characters = {}
	var chars = data.get("characters", {})
	if typeof(chars) == TYPE_ARRAY:
		for c in chars:
			characters[c["id"]] = c
	else:
		for k in chars.keys():
			characters[k] = chars[k]
	suspects = data.get("suspects", [])
	main_npcs = data.get("mainNpcs", [])
	ambient_npcs = data.get("ambientNpcs", [])
	time_events = data.get("timeEvents", [])
	leads = data.get("leads", [])
	endings = {}
	var ends = data.get("endings", {})
	if typeof(ends) == TYPE_DICTIONARY:
		for k in ends.keys():
			endings[k] = ends[k]
	else:
		for e in ends:
			endings[e["id"]] = e
	districts = data.get("districts", [])
	var pls = data.get("places", {})
	places = pls.values() if typeof(pls) == TYPE_DICTIONARY else pls
	interior_origins = data.get("interiorOrigins", {})
	player_start = data.get("playerStart", {})
	minutes_per_second = float(data.get("minutesPerSecond", 1.0))
	start_minutes = float(data.get("startMinutes", 0.0))
	deadline_minutes = float(data.get("deadlineMinutes", 1440.0))
	var evs = data.get("evidence", {})
	var ev_list = evs.values() if typeof(evs) == TYPE_DICTIONARY else evs
	for e in ev_list:
		evidence[e["id"]] = {
			"id": e["id"],
			"title": e.get("name", e.get("title", "")),
			"summary": e.get("description", e.get("summary", "")),
			"discovered": false,
			"discovered_at": -1.0,
			"location": e.get("location", ""),
			"source": e.get("source", ""),
			"reliability": e.get("reliability", "medium"),
			"links": e.get("links", []),
			"contradictions": e.get("contradictions", []),
			"required_for": e.get("required_for", []),
			"memory": e.get("memory", ""),
		}
	var mems = data.get("memories", {})
	var mem_list = mems.values() if typeof(mems) == TYPE_DICTIONARY else mems
	for m in mem_list:
		memories[m["id"]] = {
			"id": m["id"],
			"kind": m.get("kind", "statement"),
			"text": m.get("text", ""),
			"district": m.get("district", ""),
			"discovered": false,
		}

func reset_for_new_game(persist_notes: bool) -> void:
	started = true
	paused = false
	loop_count = 0
	time_minutes = start_minutes
	ending = ""
	suspect = ""
	accusation_ready = false
	current_zone = "hq"
	current_district = "central"
	evidence = {}
	load_game_data()  # reload base
	for id in evidence.keys():
		evidence[id].discovered = false
		evidence[id].discovered_at = -1.0
	for id in memories.keys():
		memories[id].discovered = false
	flags = {}
	trust = {}
	for c in characters.keys():
		trust[c] = 0
	if not persist_notes:
		notes.clear()
		pinned_notes.clear()
		notebook = {"my_notes": [], "people": [], "timeline": [], "questions": [], "pinned": []}
	dialogue_context = build_dialogue_context()
	emit_signal("state_changed")

func build_dialogue_context() -> Dictionary:
	return {
		"flags": flags,
		"evidence": discovered_evidence_ids(),
		"memory": discovered_memory_ids(),
		"trust": trust,
		"zone": current_zone,
		"district": current_district,
		"loop": loop_count,
		"time": time_minutes,
		"core_links": discovered_evidence_ids().size(),
	}

func discovered_evidence_ids() -> Array:
	var out: Array = []
	for id in evidence.keys():
		if evidence[id].discovered:
			out.append(id)
	return out

func discovered_memory_ids() -> Array:
	var out: Array = []
	for id in memories.keys():
		if memories[id].discovered:
			out.append(id)
	return out

func discover_evidence(id: String, at_minutes: float = -1.0) -> void:
	if not evidence.has(id):
		return
	if evidence[id].discovered:
		return
	evidence[id].discovered = true
	evidence[id].discovered_at = at_minutes if at_minutes >= 0 else time_minutes
	var mem_id = evidence[id].get("memory", "")
	if mem_id != "" and memories.has(mem_id):
		discover_memory(mem_id)
	emit_signal("evidence_changed", id)
	emit_signal("state_changed")

func discover_memory(id: String) -> void:
	if not memories.has(id):
		return
	if memories[id].discovered:
		return
	memories[id].discovered = true
	emit_signal("memory_added", id)
	emit_signal("state_changed")

func add_note(text: String, area: String = "my_notes") -> void:
	if text.strip_edges() == "":
		return
	if not notebook.has(area):
		notebook[area] = []
	notebook[area].append({"text": text, "time": time_minutes, "loop": loop_count})
	notes.append(text)
	emit_signal("state_changed")

func pin_note(text: String) -> void:
	if text.strip_edges() == "":
		return
	pinned_notes.append(text)
	if not notebook.pinned:
		notebook.pinned = []
	notebook.pinned.append({"text": text, "time": time_minutes, "loop": loop_count})
	emit_signal("state_changed")

func add_memory_text(text: String) -> void:
	add_note(text, "my_notes")

func set_flag(key: String, value: Variant) -> void:
	flags[key] = value
	emit_signal("state_changed")

func get_flag(key: String, default_value: Variant = null) -> Variant:
	return flags.get(key, default_value)

func set_trust(id: String, value: int) -> void:
	trust[id] = value
	emit_signal("state_changed")

func adjust_trust(id: String, delta: int) -> void:
	trust[id] = int(trust.get(id, 0)) + delta
	emit_signal("state_changed")

func can_accuse() -> bool:
	# True proof requires independent corroboration.
	var required := ["access_log", "van_photo", "van_signout", "triage_record", "pump_holding_evidence"]
	for id in required:
		if not evidence.has(id) or not evidence[id].discovered:
			return false
	return true

func evaluate_ending() -> String:
	if can_accuse() and flags.get("accused_gaku", false):
		return "A"
	if time_minutes >= deadline_minutes:
		return "B"
	if discovered_evidence_ids().size() >= 8:
		return "C"
	return ""

func reset_loop() -> void:
	loop_count += 1
	var saved_loop = loop_count
	# Preserve notes and memories knowledge.
	var saved_notes = notebook.duplicate(true)
	var saved_pinned = pinned_notes.duplicate()
	var saved_memories = {}
	for id in memories.keys():
		saved_memories[id] = memories[id].discovered
	var saved_evidence_knowledge = {}
	for id in evidence.keys():
		saved_evidence_knowledge[id] = evidence[id].discovered
	reset_for_new_game(true)
	loop_count = saved_loop
	# Restore persistent knowledge.
	for id in saved_memories.keys():
		if saved_memories[id] and memories.has(id):
			memories[id].discovered = true
	for id in saved_evidence_knowledge.keys():
		if saved_evidence_knowledge[id] and evidence.has(id):
			evidence[id].discovered = true
			evidence[id].discovered_at = -1.0
	notebook = saved_notes
	pinned_notes = saved_pinned
	flags["loop_count"] = loop_count
	emit_signal("loop_reset")
	emit_signal("state_changed")

func save_to_disk(slot: String = "autosave") -> bool:
	var payload := {
		"version": SAVE_VERSION,
		"loop_count": loop_count,
		"time_minutes": time_minutes,
		"current_zone": current_zone,
		"current_district": current_district,
		"evidence": evidence,
		"memories": memories,
		"flags": flags,
		"trust": trust,
		"notebook": notebook,
		"pinned_notes": pinned_notes,
		"notes": notes,
		"suspect": suspect,
		"player_position": {"x": player_position.x, "y": player_position.y, "z": player_position.z},
		"player_rotation": player_rotation,
	}
	var f := FileAccess.open("user://" + slot + ".json", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	return true

func load_from_disk(slot: String = "autosave") -> bool:
	var path := "user://" + slot + ".json"
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	loop_count = int(parsed.get("loop_count", 0))
	time_minutes = float(parsed.get("time_minutes", start_minutes))
	current_zone = str(parsed.get("current_zone", "hq"))
	current_district = str(parsed.get("current_district", "central"))
	evidence = parsed.get("evidence", evidence)
	memories = parsed.get("memories", memories)
	flags = parsed.get("flags", {})
	trust = parsed.get("trust", trust)
	notebook = parsed.get("notebook", notebook)
	pinned_notes.clear()
	for n in parsed.get("pinned_notes", []):
		pinned_notes.append(str(n))
	notes.clear()
	for n in parsed.get("notes", []):
		notes.append(str(n))
	suspect = str(parsed.get("suspect", ""))
	var p = parsed.get("player_position", {})
	player_position = Vector3(float(p.get("x", 0)), float(p.get("y", 0)), float(p.get("z", 0)))
	player_rotation = float(parsed.get("player_rotation", 0))
	started = true
	emit_signal("state_changed")
	return true
