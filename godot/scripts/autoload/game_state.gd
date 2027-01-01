extends Node

const SAVE_VERSION := 2
const GAME_DATA_PARTS := 9
const GAME_DATA_PLAIN := "res://data/game_data.json"
const ARCHIVE_PATH := "user://archive.json"

var data: Dictionary = {}
var started := false
var paused := false
var loop_count := 0
var time_minutes := 0.0
var deadline_minutes := 0.0
var start_minutes := 0.0
var minutes_per_second := 2.4
var current_zone := "city"
var current_district := "central"

var evidence: Dictionary = {}
var memories: Dictionary = {}
var archive_memory: Dictionary = {}
var evidence_memory: Dictionary = {}
var flags: Dictionary = {}
var trust: Dictionary = {}
var links: Array = []
var notes: Array = []
var pinned_notes: Array = []
var notebook: Dictionary = {
	"my_notes": [],
	"people": {},
	"timeline": [],
	"questions": [],
	"pinned": [],
	"pinned_notes": [],
}
var suspect := ""
var ending := ""
var player_position := Vector3.ZERO
var player_rotation := 0.0
var received_events: Dictionary = {}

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
var places_by_id: Dictionary = {}
var interior_origins: Dictionary = {}
var player_start: Dictionary = {}

var dialogue_context: Dictionary = {}
var loading := false
var input_locked := false
var uid_counter := 0

signal state_changed
signal evidence_changed(id: String)
signal memory_added(id: String)
signal time_changed(minutes: float)
signal loop_reset
signal ending_reached(id: String)
signal loading_changed(value: bool)
signal notify(title: String, body: String, tone: String)

func _ready() -> void:
	load_game_data()
	reset_for_new_game(false, true)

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
	places = []
	places_by_id = {}
	var pls = data.get("places", {})
	if typeof(pls) == TYPE_DICTIONARY:
		for k in pls.keys():
			places_by_id[k] = pls[k]
			places.append(pls[k])
	else:
		for p in pls:
			places_by_id[p["id"]] = p
			places.append(p)
	interior_origins = data.get("interiorOrigins", {})
	player_start = data.get("playerStart", {})
	minutes_per_second = float(data.get("minutesPerSecond", 2.4))
	start_minutes = float(data.get("startMinutes", 480.0))
	deadline_minutes = float(data.get("deadlineMinutes", 1920.0))
	evidence_memory = data.get("evidenceMemory", {})
	evidence = {}
	var evs = data.get("evidence", {})
	var ev_list = evs.values() if typeof(evs) == TYPE_DICTIONARY else evs
	for e in ev_list:
		var eid := str(e["id"])
		evidence[eid] = {
			"id": eid,
			"title": e.get("name", e.get("title", "")),
			"short": e.get("short", ""),
			"kind": e.get("kind", "document"),
			"summary": e.get("description", e.get("summary", "")),
			"discovered": false,
			"discovered_at": -1.0,
			"location": e.get("location", ""),
			"source": e.get("source", ""),
			"timestamp": e.get("timestamp", ""),
			"reliability": e.get("reliability", "medium"),
			"links": e.get("links", []),
			"contradictions": e.get("contradictions", []),
			"required_for": e.get("required_for", []),
			"characters": e.get("characters", []),
			"memory": str(evidence_memory.get(eid, e.get("memory", ""))),
		}
	memories = {}
	var mems = data.get("memories", {})
	var mem_list = mems.values() if typeof(mems) == TYPE_DICTIONARY else mems
	for m in mem_list:
		memories[str(m["id"])] = {
			"id": str(m["id"]),
			"kind": m.get("kind", "statement"),
			"text": m.get("text", ""),
			"district": m.get("district", ""),
			"discovered": false,
		}

func _new_notebook() -> Dictionary:
	return {
		"my_notes": [],
		"people": {},
		"timeline": [],
		"questions": [],
		"pinned": [],
		"pinned_notes": [],
	}

func reset_for_new_game(persist_notes: bool, quiet: bool = false) -> void:
	started = true
	paused = false
	loop_count = 0
	time_minutes = start_minutes
	ending = ""
	suspect = ""
	current_zone = "city"
	current_district = "central"
	received_events = {}
	links = []
	flags = {}
	trust = {}
	evidence = {}
	memories = {}
	load_game_data()
	for c in characters.keys():
		trust[c] = 0
	if not persist_notes:
		notes.clear()
		pinned_notes.clear()
		notebook = _new_notebook()
		archive_memory = {}
		_clear_archive_file()
	dialogue_context = build_dialogue_context()
	if not quiet:
		emit_signal("state_changed")

func _clear_archive_file() -> void:
	if FileAccess.file_exists(ARCHIVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ARCHIVE_PATH))

func build_dialogue_context() -> Dictionary:
	var st := stats()
	return {
		"flags": flags,
		"evidence": discovered_evidence_ids(),
		"memory": archive_memory.keys(),
		"trust": trust,
		"zone": current_zone,
		"district": current_district,
		"loop": loop_count,
		"time": time_minutes,
		"time_min": time_minutes,
		"timeMin": time_minutes,
		"suspect": suspect,
		"core_links": st.core_links,
		"coreLinks": st.core_links,
		"sources": st.sources,
		"contradictions": st.contradictions,
		"links": links.size(),
	}

func discovered_evidence_ids() -> Array:
	var out: Array = []
	for id in evidence.keys():
		if evidence[id].discovered:
			out.append(id)
	return out

func discovered_memory_ids() -> Array:
	return archive_memory.keys()

func discover_evidence(id: String, at_minutes: float = -1.0) -> bool:
	if not evidence.has(id):
		return false
	if evidence[id].discovered:
		return false
	evidence[id].discovered = true
	evidence[id].discovered_at = at_minutes if at_minutes >= 0 else time_minutes
	var mem_id = str(evidence[id].get("memory", ""))
	if mem_id != "" and memories.has(mem_id):
		discover_memory(mem_id)
	record_timeline("Logged evidence: " + str(evidence[id].title), "evidence")
	emit_signal("evidence_changed", id)
	emit_signal("state_changed")
	return true

func discover_memory(id: String, silent: bool = false) -> bool:
	if not memories.has(id):
		return false
	var is_new := not archive_memory.has(id)
	archive_memory[id] = true
	memories[id].discovered = true
	if is_new:
		if not silent:
			record_timeline("MEMORY — " + str(memories[id].text), "memory")
			emit_signal("memory_added", id)
		_persist_archive()
	emit_signal("state_changed")
	return is_new

func record_timeline(text: String, kind: String = "event", persist: bool = true) -> void:
	if text.strip_edges() == "":
		return
	var tl: Array = notebook.get("timeline", [])
	tl.push_front({"id": _uid("tl"), "text": text, "kind": kind, "time": time_minutes, "loop": loop_count})
	if tl.size() > 200:
		tl.resize(200)
	notebook["timeline"] = tl
	if persist:
		_persist_archive()

func _uid(prefix: String) -> String:
	uid_counter += 1
	return "%s_%d_%d" % [prefix, int(time_minutes), uid_counter]

func add_note(text: String, area: String = "my_notes") -> bool:
	var t := text.strip_edges()
	if t == "":
		return false
	t = t.substr(0, 600)
	var entry := {"id": _uid("note"), "text": t, "time": time_minutes, "loop": loop_count}
	if area == "people":
		add_person_note("general", t)
		return true
	if not notebook.has("my_notes"):
		notebook["my_notes"] = []
	notebook["my_notes"].push_front(entry)
	notes.append(t)
	record_timeline("Note: " + t, "note")
	_persist_archive()
	emit_signal("state_changed")
	return true

func add_person_note(person_id: String, text: String) -> void:
	var t := text.strip_edges()
	if t == "":
		return
	if not notebook.has("people"):
		notebook["people"] = {}
	var people: Dictionary = notebook["people"]
	if not people.has(person_id):
		people[person_id] = []
	people[person_id].push_front({"id": _uid("pn"), "text": t.substr(0, 400), "time": time_minutes, "loop": loop_count})
	if people[person_id].size() > 12:
		people[person_id].resize(12)
	notebook["people"] = people
	record_timeline("Observation about %s: %s" % [person_id.capitalize(), t], "note")
	_persist_archive()
	emit_signal("state_changed")

func add_question(text: String) -> bool:
	var t := text.strip_edges()
	if t == "":
		return false
	var qs: Array = notebook.get("questions", [])
	qs.append({"id": _uid("q"), "text": t.substr(0, 300), "done": false, "time": time_minutes, "loop": loop_count})
	notebook["questions"] = qs
	_persist_archive()
	emit_signal("state_changed")
	return true

func toggle_question(id: String) -> void:
	for q in notebook.get("questions", []):
		if q.get("id", "") == id:
			q["done"] = not q.get("done", false)
	_persist_archive()
	emit_signal("state_changed")

func remove_question(id: String) -> void:
	var out: Array = []
	for q in notebook.get("questions", []):
		if q.get("id", "") != id:
			out.append(q)
	notebook["questions"] = out
	_persist_archive()
	emit_signal("state_changed")

func toggle_pin(evidence_id: String) -> void:
	var pinned: Array = notebook.get("pinned", [])
	if pinned.has(evidence_id):
		pinned.erase(evidence_id)
	else:
		pinned.push_front(evidence_id)
	notebook["pinned"] = pinned
	_persist_archive()
	emit_signal("state_changed")

func pin_note(text: String) -> void:
	var t := text.strip_edges()
	if t == "":
		return
	pinned_notes.append(t)
	if not notebook.has("pinned_notes"):
		notebook["pinned_notes"] = []
	notebook["pinned_notes"].push_front({"id": _uid("pin"), "text": t.substr(0, 300), "time": time_minutes, "loop": loop_count})
	_persist_archive()
	emit_signal("state_changed")

func unpin_note(index: int) -> void:
	var pn: Array = notebook.get("pinned_notes", [])
	if index >= 0 and index < pn.size():
		pn.remove_at(index)
	notebook["pinned_notes"] = pn
	if index >= 0 and index < pinned_notes.size():
		pinned_notes.remove_at(index)
	_persist_archive()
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

func apply_effect(eff: Variant) -> void:
	if typeof(eff) != TYPE_DICTIONARY:
		return
	var eff_d: Dictionary = eff
	for id in eff_d.get("evidence", []):
		if discover_evidence(str(id)):
			var ev = evidence.get(str(id), {})
			emit_signal("notify", "EVIDENCE LOGGED", str(ev.get("title", id)), "evidence")
	for id in eff_d.get("memory", []):
		if discover_memory(str(id)):
			var mem = memories.get(str(id), {})
			emit_signal("notify", "MEMORY", str(mem.get("text", id)), "memory")
	var f = eff_d.get("flags", {})
	if typeof(f) == TYPE_DICTIONARY:
		for k in f.keys():
			set_flag(str(k), f[k])
			if str(k) == "gave_case_to_gaku" and bool(f[k]):
				record_timeline("Handed the case file to Gaku. The investigation is compromised.", "event")
	var tr = eff_d.get("trust", {})
	if typeof(tr) == TYPE_DICTIONARY:
		for k in tr.keys():
			adjust_trust(str(k), int(tr[k]))
	for n in eff_d.get("notifications", []):
		var text := str(n)
		if text.to_upper().contains("EVIDENCE LOGGED"):
			emit_signal("notify", "EVIDENCE LOGGED", text.replace("EVIDENCE LOGGED:", "").strip_edges(), "evidence")
		elif text.to_upper().contains("DECISION") or text.to_upper().contains("COMPROMISED"):
			emit_signal("notify", "DECISION", text, "alert")
		else:
			emit_signal("notify", "NOTE", text, "info")

# ------------------------------ evidence board ------------------------------

func find_link_rule(a: String, b: String) -> Dictionary:
	for r in link_rules:
		if (r.get("a", "") == a and r.get("b", "") == b) or (r.get("a", "") == b and r.get("b", "") == a):
			return r
	return {}

func compare(a: String, b: String) -> Dictionary:
	var out := {"has_rule": false, "rule": {}, "is_new": false, "text": "", "relation": ""}
	if a == b or a == "" or b == "":
		return out
	if not evidence.has(a) or not evidence.has(b):
		return out
	if not evidence[a].discovered or not evidence[b].discovered:
		return out
	var rule := find_link_rule(a, b)
	if rule.is_empty():
		out["text"] = "No clear connection between these two pieces."
		return out
	out["has_rule"] = true
	out["rule"] = rule
	out["text"] = str(rule.get("text", ""))
	out["relation"] = str(rule.get("relation", "supports"))
	if not links.has(str(rule.get("id", ""))):
		links.append(str(rule.get("id", "")))
		out["is_new"] = true
		record_timeline(("Contradiction: " if out["relation"] == "contradicts" else "Link: ") + out["text"], "link")
		emit_signal("state_changed")
	return out

func discovered_rules() -> Array:
	var out: Array = []
	for r in link_rules:
		if links.has(str(r.get("id", ""))):
			out.append(r)
	return out

func stats() -> Dictionary:
	var core_links := 0
	var contradictions := 0
	var source_set := {}
	var sources: Array = []
	var rules := discovered_rules()
	for r in rules:
		if str(r.get("implicating", "")) != suspect or suspect == "":
			continue
		if bool(r.get("core", false)):
			core_links += 1
			var sk := str(r.get("sourceKey", ""))
			if sk != "" and not source_set.has(sk):
				source_set[sk] = true
				sources.append(str(r.get("sourceLabel", sk)))
		if str(r.get("relation", "")) == "contradicts":
			contradictions += 1
	return {
		"core_links": core_links,
		"coreLinks": core_links,
		"sources": source_set.size(),
		"contradictions": contradictions,
		"total_links": rules.size(),
		"source_list": sources,
	}

func is_case_compromised() -> bool:
	return bool(flags.get("caseCompromised", false)) or bool(flags.get("gave_case_to_gaku", false))

func case_checklist() -> Dictionary:
	var st := stats()
	var has_pump: bool = evidence.has("pump_holding_evidence") and bool(evidence["pump_holding_evidence"].discovered)
	return {
		"suspect_gaku": suspect == "gaku",
		"core_links": st.core_links,
		"sources": st.sources,
		"contradictions": st.contradictions,
		"has_pump": has_pump,
		"compromised": is_case_compromised(),
	}

func valid_case() -> bool:
	var c := case_checklist()
	return bool(c.suspect_gaku) and int(c.core_links) >= 3 and int(c.sources) >= 3 and int(c.contradictions) >= 1 and bool(c.has_pump) and not bool(c.compromised)

func can_accuse() -> bool:
	return valid_case()

func transmit_case() -> String:
	if suspect == "" or is_case_compromised() or bool(flags.get("caseTransmitted", false)):
		return ""
	if valid_case():
		flags["caseTransmitted"] = true
		record_timeline("Case file transmitted to the duty desk. Accepted.", "event")
		emit_signal("notify", "CASE ACCEPTED", "The duty desk accepts the file against Gaku Yashiro. Request tactical backup now.", "link")
		save_to_disk()
		emit_signal("state_changed")
		return "accepted"
	var kind := "C" if suspect == "gaku" else "B"
	return kind

func request_backup() -> bool:
	if not (valid_case() and bool(flags.get("caseTransmitted", false)) and not bool(flags.get("backupOrdered", false))):
		return false
	flags["backupOrdered"] = true
	record_timeline("Tactical backup requested for Pump Station 9.", "event")
	emit_signal("notify", "TACTICAL BACKUP ORDERED", "Units move toward Pump Station 9. Get there before Gaku moves Kayo — the backup arrives with you.", "alert")
	save_to_disk()
	emit_signal("state_changed")
	return true

func evaluate_ending() -> String:
	if bool(flags.get("backupOrdered", false)) and valid_case():
		return "A"
	if time_minutes >= deadline_minutes:
		return "B"
	return ""

func set_suspect(id: String) -> void:
	if suspect == id:
		return
	suspect = id
	if id == "":
		record_timeline("Cleared the named suspect.", "event")
	else:
		var nm := str(characters.get(id, {}).get("name", id))
		record_timeline("Named %s as the suspect." % nm, "event")
	emit_signal("state_changed")

# ------------------------------ time loop ------------------------------

func rewind() -> void:
	loop_count += 1
	time_minutes = start_minutes
	current_zone = "city"
	current_district = "central"
	received_events = {}
	links = []
	suspect = ""
	ending = ""
	flags = {}
	trust = {}
	evidence = {}
	memories = {}
	load_game_data()
	for c in characters.keys():
		trust[c] = 0
	for id in archive_memory.keys():
		if memories.has(id):
			memories[id].discovered = true
	record_timeline("The clock struck 08:00 again. Loop %d begins." % (loop_count + 1), "event")
	_persist_archive()
	emit_signal("loop_reset")
	emit_signal("state_changed")

func reset_loop() -> void:
	rewind()

func display_loop() -> int:
	return loop_count + 1

func clock_label() -> String:
	var m := fposmod(time_minutes, 1440.0)
	return "%02d:%02d" % [int(m / 60.0), int(m) % 60]

func deadline_label() -> String:
	var remaining: float = max(0.0, deadline_minutes - time_minutes)
	var hh := int(remaining / 60.0)
	var mm := int(remaining) % 60
	if hh > 0:
		return "%dh %02dm to deadline" % [hh, mm]
	return "%dm to deadline" % mm

func district_at(p: Vector3) -> String:
	for d in districts:
		var b = d.get("bounds", [])
		if b.size() == 4 and p.x >= float(b[0]) and p.x <= float(b[1]) and p.z >= float(b[2]) and p.z <= float(b[3]):
			return str(d.get("id", "central"))
	return "central"

func district_def(id: String) -> Dictionary:
	for d in districts:
		if str(d.get("id", "")) == id:
			return d
	return {"id": id, "name": id.capitalize(), "short": id.to_upper(), "color": "#d6a041", "blurb": ""}

func place_def(place_id: String) -> Dictionary:
	return places_by_id.get(place_id, {})

func place_for_zone(zone: String) -> Dictionary:
	for p in places:
		if str(p.get("zone", "")) == zone:
			return p
	return {}

# ------------------------------ persistence ------------------------------

func _persist_archive() -> void:
	var payload := {
		"version": SAVE_VERSION,
		"loop_count": loop_count,
		"archive_memory": archive_memory,
		"notebook": notebook,
		"notes": notes,
		"pinned_notes": pinned_notes,
	}
	_write_json_atomic(ARCHIVE_PATH, payload)

func _write_json_atomic(path: String, payload: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists(path.get_file()):
		dir.remove(path.get_file())
	var err := dir.rename(tmp.get_file(), path.get_file())
	if err != OK:
		# Fallback: direct write.
		var f2 := FileAccess.open(path, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_string(JSON.stringify(payload))
		f2.close()
	return true

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}

func save_to_disk(slot: String = "autosave") -> bool:
	var payload := {
		"version": SAVE_VERSION,
		"loop_count": loop_count,
		"time_minutes": time_minutes,
		"current_zone": current_zone,
		"current_district": current_district,
		"evidence": evidence,
		"memories": memories,
		"archive_memory": archive_memory,
		"flags": flags,
		"trust": trust,
		"links": links,
		"notebook": notebook,
		"pinned_notes": pinned_notes,
		"notes": notes,
		"received_events": received_events,
		"suspect": suspect,
		"ending": ending,
		"player_position": {"x": player_position.x, "y": player_position.y, "z": player_position.z},
		"player_rotation": player_rotation,
	}
	var ok := _write_json_atomic("user://" + slot + ".json", payload)
	_persist_archive()
	return ok

func load_from_disk(slot: String = "autosave") -> bool:
	var path := "user://" + slot + ".json"
	var parsed := _read_json(path)
	if parsed.is_empty():
		return false
	if int(parsed.get("version", 0)) < 1:
		return false
	# Reload the base data so every evidence item exists before restoring state.
	evidence = {}
	memories = {}
	load_game_data()
	loop_count = int(parsed.get("loop_count", 0))
	time_minutes = float(parsed.get("time_minutes", start_minutes))
	current_zone = str(parsed.get("current_zone", "city"))
	current_district = str(parsed.get("current_district", "central"))
	flags = parsed.get("flags", {}) if typeof(parsed.get("flags", {})) == TYPE_DICTIONARY else {}
	trust = parsed.get("trust", {}) if typeof(parsed.get("trust", {})) == TYPE_DICTIONARY else {}
	for c in characters.keys():
		if not trust.has(c):
			trust[c] = 0
	links = parsed.get("links", []) if typeof(parsed.get("links", [])) == TYPE_ARRAY else []
	received_events = parsed.get("received_events", {}) if typeof(parsed.get("received_events", {})) == TYPE_DICTIONARY else {}
	suspect = str(parsed.get("suspect", ""))
	ending = str(parsed.get("ending", ""))
	var ev = parsed.get("evidence", {})
	if typeof(ev) == TYPE_DICTIONARY:
		for id in ev.keys():
			if evidence.has(id) and typeof(ev[id]) == TYPE_DICTIONARY:
				evidence[id]["discovered"] = bool(ev[id].get("discovered", false))
				evidence[id]["discovered_at"] = float(ev[id].get("discovered_at", -1.0))
	var mem = parsed.get("memories", {})
	archive_memory = parsed.get("archive_memory", {}) if typeof(parsed.get("archive_memory", {})) == TYPE_DICTIONARY else {}
	if typeof(mem) == TYPE_DICTIONARY:
		for id in mem.keys():
			if memories.has(id) and typeof(mem[id]) == TYPE_DICTIONARY and bool(mem[id].get("discovered", false)):
				memories[id]["discovered"] = true
				archive_memory[id] = true
	notebook = _new_notebook()
	var nb = parsed.get("notebook", {})
	if typeof(nb) == TYPE_DICTIONARY:
		for k in notebook.keys():
			if nb.has(k):
				notebook[k] = nb[k]
	if typeof(notebook.get("people")) != TYPE_DICTIONARY:
		notebook["people"] = {}
	notes.clear()
	for n in parsed.get("notes", []):
		notes.append(str(n))
	pinned_notes.clear()
	for n in parsed.get("pinned_notes", []):
		pinned_notes.append(str(n))
	var p = parsed.get("player_position", {})
	if typeof(p) == TYPE_DICTIONARY:
		player_position = Vector3(float(p.get("x", 0)), float(p.get("y", 0)), float(p.get("z", 0)))
	player_rotation = float(parsed.get("player_rotation", 0))
	_merge_archive()
	started = true
	emit_signal("state_changed")
	return true

func _merge_archive() -> void:
	var arch := _read_json(ARCHIVE_PATH)
	if arch.is_empty():
		return
	var am = arch.get("archive_memory", {})
	if typeof(am) == TYPE_DICTIONARY:
		for id in am.keys():
			if bool(am[id]) and memories.has(id):
				archive_memory[id] = true
				memories[id]["discovered"] = true
	var anb = arch.get("notebook", {})
	if typeof(anb) == TYPE_DICTIONARY:
		_merge_list_unique(notebook, anb, "my_notes", "text")
		_merge_list_unique(notebook, anb, "timeline", "text")
		_merge_list_unique(notebook, anb, "questions", "text")
		_merge_list_unique(notebook, anb, "pinned_notes", "text")
		var ap = anb.get("people", {})
		if typeof(ap) == TYPE_DICTIONARY:
			var myp: Dictionary = notebook.get("people", {})
			for pid in ap.keys():
				if not myp.has(pid):
					myp[pid] = ap[pid]
			notebook["people"] = myp

func _merge_list_unique(dst: Dictionary, src: Dictionary, key: String, field: String) -> void:
	var have := {}
	for e in dst.get(key, []):
		if typeof(e) == TYPE_DICTIONARY:
			have[str(e.get(field, ""))] = true
	for e in src.get(key, []):
		if typeof(e) == TYPE_DICTIONARY and not have.has(str(e.get(field, ""))):
			var arr: Array = dst.get(key, [])
			arr.append(e)
			dst[key] = arr

func has_save_data() -> bool:
	return FileAccess.file_exists("user://autosave.json")
