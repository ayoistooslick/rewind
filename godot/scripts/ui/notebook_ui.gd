extends PanelContainer

## Field notebook: My Notes, People, Timeline, Questions and Pinned Notes.
## Everything here persists across loops and saved sessions.

const UIKit = preload("res://scripts/ui/ui_kit.gd")

var game: Node = null
var tabs: TabContainer
var notes_input: LineEdit
var notes_list: VBoxContainer
var people_list: VBoxContainer
var person_name: Label
var person_role: Label
var person_bio: Label
var person_trust: Label
var person_obs: VBoxContainer
var person_input: LineEdit
var selected_person := "satoru"
var timeline_list: VBoxContainer
var leads_list: VBoxContainer
var questions_list: VBoxContainer
var question_input: LineEdit
var pinned_list: VBoxContainer

const LEAD_DONE := {
	"lead_gaku": {"flag": "met_gaku"},
	"lead_casefile": {"evidence": ["kayo_case_file"]},
	"lead_annex": {"evidence": ["access_log"]},
	"lead_kayo": {"evidence": ["kayo_diary", "kayo_calendar"]},
	"lead_airi": {"evidence": ["van_photo", "airi_statement"]},
	"lead_kenya": {"evidence": ["transit_garage_log", "van_signout", "cctv_request"]},
	"lead_hiromi": {"evidence": ["hiromi_statement", "triage_record"]},
	"lead_sachiko": {"evidence": ["sachiko_statement", "harborlight_clipping"]},
	"lead_board": {"links": 1},
	"lead_pump": {"evidence": ["pump_holding_evidence"]},
}

func setup(game_node: Node) -> void:
	game = game_node
	visible = false
	theme = UIKit.make_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -530
	offset_right = 530
	offset_top = -300
	offset_bottom = 300
	custom_minimum_size = Vector2(1060, 600)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	# Header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	head.add_child(UIKit.label("FIELD NOTEBOOK", 30, UIKit.CREAM, "display"))
	var sub := UIKit.label("CASE 24-117 · HINAZUKI, K.", 16, UIKit.AMBER, "heading")
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	var close := UIKit.button("CLOSE  ✕", false, 40)
	close.custom_minimum_size = Vector2(110, 40)
	close.pressed.connect(func(): close_notebook())
	head.add_child(close)
	root.add_child(UIKit.divider())
	# Tabs
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	_build_notes_tab()
	_build_people_tab()
	_build_timeline_tab()
	_build_questions_tab()
	_build_pinned_tab()
	tabs.tab_changed.connect(func(_idx): refresh())
	refresh()

func _scroll(content: Control, min_h: float = 360.0) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, min_h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return sc

func _build_notes_tab() -> void:
	var v := VBoxContainer.new()
	v.name = "My Notes"
	v.add_theme_constant_override("separation", 8)
	tabs.add_child(v)
	v.add_child(UIKit.label("Personal observations survive every rewind. Write down what you notice.", 15, UIKit.MUTED, "body"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	notes_input = LineEdit.new()
	notes_input.placeholder_text = "Write an observation..."
	notes_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_input.custom_minimum_size = Vector2(0, 46)
	notes_input.text_submitted.connect(func(_t): _add_note())
	row.add_child(notes_input)
	var add := UIKit.button("ADD NOTE", true, 46)
	add.custom_minimum_size = Vector2(130, 46)
	add.pressed.connect(_add_note)
	row.add_child(add)
	notes_list = VBoxContainer.new()
	notes_list.add_theme_constant_override("separation", 6)
	v.add_child(_scroll(notes_list, 330))

func _build_people_tab() -> void:
	var h := HBoxContainer.new()
	h.name = "People"
	h.add_theme_constant_override("separation", 14)
	tabs.add_child(h)
	people_list = VBoxContainer.new()
	people_list.add_theme_constant_override("separation", 5)
	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(250, 0)
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.add_child(people_list)
	h.add_child(left_scroll)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	h.add_child(right)
	person_name = UIKit.label("", 28, UIKit.CREAM, "display")
	right.add_child(person_name)
	person_role = UIKit.label("", 16, UIKit.AMBER, "heading")
	right.add_child(person_role)
	person_trust = UIKit.label("", 14, UIKit.MUTED, "body")
	right.add_child(person_trust)
	person_bio = UIKit.wrapped("", 15, UIKit.TEXT, "body")
	right.add_child(person_bio)
	right.add_child(UIKit.divider())
	right.add_child(UIKit.label("OBSERVATIONS", 15, UIKit.MUTED, "heading"))
	person_obs = VBoxContainer.new()
	person_obs.add_theme_constant_override("separation", 4)
	right.add_child(_scroll(person_obs, 150))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	right.add_child(row)
	person_input = LineEdit.new()
	person_input.placeholder_text = "Record something about this person..."
	person_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	person_input.custom_minimum_size = Vector2(0, 44)
	person_input.text_submitted.connect(func(_t): _add_person_note())
	row.add_child(person_input)
	var add := UIKit.button("RECORD", true, 44)
	add.custom_minimum_size = Vector2(110, 44)
	add.pressed.connect(_add_person_note)
	row.add_child(add)

func _build_timeline_tab() -> void:
	var v := VBoxContainer.new()
	v.name = "Timeline"
	v.add_theme_constant_override("separation", 6)
	tabs.add_child(v)
	v.add_child(UIKit.label("Everything you have logged, newest first. Timestamps show the clock time when it was recorded.", 15, UIKit.MUTED, "body"))
	timeline_list = VBoxContainer.new()
	timeline_list.add_theme_constant_override("separation", 4)
	v.add_child(_scroll(timeline_list, 400))

func _build_questions_tab() -> void:
	var v := VBoxContainer.new()
	v.name = "Questions"
	v.add_theme_constant_override("separation", 8)
	tabs.add_child(v)
	v.add_child(UIKit.label("OPEN LEADS", 16, UIKit.AMBER, "heading"))
	leads_list = VBoxContainer.new()
	leads_list.add_theme_constant_override("separation", 3)
	v.add_child(leads_list)
	v.add_child(UIKit.divider())
	v.add_child(UIKit.label("MY QUESTIONS", 16, UIKit.AMBER, "heading"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	question_input = LineEdit.new()
	question_input.placeholder_text = "What do I still need to prove?"
	question_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	question_input.custom_minimum_size = Vector2(0, 44)
	question_input.text_submitted.connect(func(_t): _add_question())
	row.add_child(question_input)
	var add := UIKit.button("ADD", true, 44)
	add.custom_minimum_size = Vector2(90, 44)
	add.pressed.connect(_add_question)
	row.add_child(add)
	questions_list = VBoxContainer.new()
	questions_list.add_theme_constant_override("separation", 4)
	v.add_child(_scroll(questions_list, 120))

func _build_pinned_tab() -> void:
	var v := VBoxContainer.new()
	v.name = "Pinned Notes"
	v.add_theme_constant_override("separation", 8)
	tabs.add_child(v)
	v.add_child(UIKit.label("Pinned evidence and notes you want in front of you on the next loop.", 15, UIKit.MUTED, "body"))
	pinned_list = VBoxContainer.new()
	pinned_list.add_theme_constant_override("separation", 5)
	v.add_child(_scroll(pinned_list, 400))

func _add_note() -> void:
	if notes_input == null:
		return
	var txt := notes_input.text.strip_edges()
	if txt == "":
		return
	GameState.add_note(txt, "my_notes")
	notes_input.text = ""
	AudioManager.play_ui()
	refresh()

func _add_person_note() -> void:
	if person_input == null:
		return
	var txt := person_input.text.strip_edges()
	if txt == "":
		return
	GameState.add_person_note(selected_person, txt)
	person_input.text = ""
	AudioManager.play_ui()
	refresh()

func _add_question() -> void:
	if question_input == null:
		return
	var txt := question_input.text.strip_edges()
	if txt == "":
		return
	GameState.add_question(txt)
	question_input.text = ""
	AudioManager.play_ui()
	refresh()

func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

func refresh() -> void:
	if not is_inside_tree() and GameState.data.is_empty():
		return
	_refresh_notes()
	_refresh_people()
	_refresh_timeline()
	_refresh_questions()
	_refresh_pinned()

func _refresh_notes() -> void:
	_clear(notes_list)
	var entries: Array = GameState.notebook.get("my_notes", [])
	if entries.is_empty():
		notes_list.add_child(UIKit.wrapped("No notes yet. Open the notebook (TAB) at any time and write down what you learn.", 15, UIKit.MUTED, "body"))
		return
	for e in entries:
		var txt := str(e.get("text", ""))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIKit.style(Color("10171c"), UIKit.BORDER, 4, 10))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		tv.add_child(UIKit.wrapped(txt, 17, UIKit.CREAM, "hand"))
		var meta := UIKit.label("Loop %d · %02d:%02d" % [int(e.get("loop", 0)) + 1, int(float(e.get("time", 0)) / 60.0) % 24, int(float(e.get("time", 0))) % 60], 13, UIKit.MUTED, "body")
		tv.add_child(meta)
		var pin := UIKit.button("PIN", false, 38)
		pin.custom_minimum_size = Vector2(70, 38)
		pin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pin.pressed.connect(func():
			GameState.pin_note(txt)
			AudioManager.play_ui()
			refresh())
		h.add_child(pin)
		notes_list.add_child(card)

func _refresh_people() -> void:
	_clear(people_list)
	var ids: Array = ["satoru", "gaku", "kayo", "kenya", "airi", "hiromi", "sachiko", "jun"]
	for id in ids:
		var c: Dictionary = GameState.characters.get(id, {})
		if c.is_empty():
			continue
		var b := Button.new()
		b.text = str(c.get("shortName", c.get("name", id)))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(230, 42)
		if id == selected_person:
			b.add_theme_stylebox_override("normal", UIKit.style(Color("2a343c"), UIKit.AMBER, 4, 10))
			b.add_theme_color_override("font_color", UIKit.AMBER_BRIGHT)
		b.pressed.connect(func():
			selected_person = id
			_refresh_people())
		people_list.add_child(b)
	var c: Dictionary = GameState.characters.get(selected_person, {})
	person_name.text = str(c.get("name", selected_person.capitalize()))
	person_role.text = str(c.get("role", "")).to_upper()
	var trust_v := int(GameState.trust.get(selected_person, 0))
	person_trust.text = "TRUST  %s%d" % ["+" if trust_v > 0 else "", trust_v]
	person_bio.text = str(c.get("bio", ""))
	_clear(person_obs)
	var notes: Array = []
	var nb_people = GameState.notebook.get("people", {})
	if typeof(nb_people) == TYPE_DICTIONARY:
		notes = nb_people.get(selected_person, [])
	# Auto-observations: what the case file says about this person.
	for ev_id in GameState.discovered_evidence_ids():
		var ev: Dictionary = GameState.evidence.get(ev_id, {})
		if (ev.get("characters", []) as Array).has(selected_person):
			person_obs.add_child(UIKit.wrapped("• %s — %s" % [str(ev.get("title", "")), str(ev.get("short", ev.get("summary", "")))], 14, UIKit.TEXT, "body"))
	for n in notes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var l := UIKit.wrapped("✎ " + str(n.get("text", "")), 17, UIKit.CREAM, "hand")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		person_obs.add_child(row)
	if notes.is_empty() and person_obs.get_child_count() == 0:
		person_obs.add_child(UIKit.wrapped("No observations recorded yet.", 14, UIKit.MUTED, "body"))

func _refresh_timeline() -> void:
	_clear(timeline_list)
	var entries: Array = GameState.notebook.get("timeline", []).duplicate()
	entries.reverse()
	if entries.is_empty():
		timeline_list.add_child(UIKit.wrapped("Nothing logged yet. Evidence, links, memories and notes appear here.", 15, UIKit.MUTED, "body"))
		return
	for e in entries:
		var kind := str(e.get("kind", "event"))
		var col := UIKit.TEXT
		match kind:
			"evidence": col = UIKit.AMBER_BRIGHT
			"link": col = UIKit.GOOD
			"memory": col = Color("b9a0d6")
			"note": col = UIKit.CREAM
			"alert": col = UIKit.DANGER
		var t := float(e.get("time", 0))
		var stamp := "%02d:%02d · L%d" % [int(t / 60.0) % 24, int(t) % 60, int(e.get("loop", 0)) + 1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var st := UIKit.label(stamp, 14, UIKit.MUTED, "sub")
		st.custom_minimum_size = Vector2(96, 0)
		st.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(st)
		var body := UIKit.wrapped(str(e.get("text", "")), 15, col, "hand" if kind == "note" else "body")
		row.add_child(body)
		timeline_list.add_child(row)

func _lead_done(lead_id: String) -> bool:
	var rule: Dictionary = LEAD_DONE.get(lead_id, {})
	if rule.has("flag"):
		return bool(GameState.flags.get(str(rule["flag"]), false))
	if rule.has("evidence"):
		for eid in rule["evidence"]:
			if GameState.evidence.has(eid) and bool(GameState.evidence[eid].discovered):
				return true
	if rule.has("links"):
		return GameState.links.size() >= int(rule["links"])
	return false

func _refresh_questions() -> void:
	_clear(leads_list)
	for lead in GameState.leads:
		var lid := str(lead.get("id", ""))
		var done := _lead_done(lid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(UIKit.label("✓" if done else "○", 16, UIKit.GOOD if done else UIKit.AMBER, "body_m"))
		row.add_child(UIKit.wrapped(str(lead.get("label", "")), 15, UIKit.MUTED if done else UIKit.TEXT, "body"))
		leads_list.add_child(row)
	_clear(questions_list)
	var qs: Array = GameState.notebook.get("questions", [])
	if qs.is_empty():
		questions_list.add_child(UIKit.wrapped("Add your own questions here to keep the case on track.", 14, UIKit.MUTED, "body"))
		return
	for q in qs:
		var qid := str(q.get("id", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var done := bool(q.get("done", false))
		var tb := Button.new()
		tb.text = "✓" if done else "○"
		tb.custom_minimum_size = Vector2(42, 38)
		tb.pressed.connect(func():
			GameState.toggle_question(qid)
			AudioManager.play_ui()
			refresh())
		row.add_child(tb)
		var l := UIKit.wrapped(str(q.get("text", "")), 15, UIKit.MUTED if done else UIKit.CREAM, "body")
		row.add_child(l)
		var rm := Button.new()
		rm.text = "✕"
		rm.custom_minimum_size = Vector2(42, 38)
		rm.pressed.connect(func():
			GameState.remove_question(qid)
			AudioManager.play_ui()
			refresh())
		row.add_child(rm)
		questions_list.add_child(row)

func _refresh_pinned() -> void:
	_clear(pinned_list)
	var pinned: Array = GameState.notebook.get("pinned", [])
	for ev_id in pinned:
		var ev: Dictionary = GameState.evidence.get(str(ev_id), {})
		if ev.is_empty():
			continue
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIKit.style(Color("10171c"), UIKit.BORDER, 4, 10))
		var v := VBoxContainer.new()
		card.add_child(v)
		var h := HBoxContainer.new()
		v.add_child(h)
		var t := UIKit.label(str(ev.get("title", ev_id)), 20, UIKit.AMBER_BRIGHT, "heading")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		var unpin := UIKit.button("UNPIN", false, 36)
		unpin.custom_minimum_size = Vector2(84, 36)
		unpin.pressed.connect(func():
			GameState.toggle_pin(str(ev_id))
			refresh())
		h.add_child(unpin)
		v.add_child(UIKit.wrapped(str(ev.get("summary", "")), 15, UIKit.TEXT, "body"))
		pinned_list.add_child(card)
	var pn: Array = GameState.notebook.get("pinned_notes", [])
	for i in range(pn.size()):
		var n: Dictionary = pn[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIKit.style(Color("10171c"), UIKit.BORDER, 4, 10))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)
		var l := UIKit.wrapped("📌 " + str(n.get("text", "")), 18, UIKit.CREAM, "hand")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var idx := i
		var unpin := UIKit.button("UNPIN", false, 36)
		unpin.custom_minimum_size = Vector2(84, 36)
		unpin.pressed.connect(func():
			GameState.unpin_note(idx)
			refresh())
		h.add_child(unpin)
		pinned_list.add_child(card)
	if pinned.is_empty() and pn.is_empty():
		pinned_list.add_child(UIKit.wrapped("Nothing pinned yet. Pin evidence from the evidence board, or pin a note from My Notes.", 15, UIKit.MUTED, "body"))

func open_notebook() -> void:
	visible = true
	refresh()
	if notes_input and not OS.has_feature("mobile") and not bool(game.get("ui").get("touch_mode") if game != null and game.get("ui") != null else false):
		notes_input.grab_focus()

func close_notebook() -> void:
	visible = false
	if game and game.has_method("on_modal_closed"):
		game.on_modal_closed()
