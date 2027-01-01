extends PanelContainer

## Evidence board: compare two pieces of evidence, review established links,
## name a suspect and test the case against the corroboration checklist.

const UIKit = preload("res://scripts/ui/ui_kit.gd")

var game: Node = null
var selected_a := ""
var selected_b := ""
var result_rule: Dictionary = {}
var result_text := ""
var result_relation := ""
var evidence_list: VBoxContainer
var detail_box: VBoxContainer
var slot_a: Label
var slot_b: Label
var compare_btn: Button
var clear_btn: Button
var result_box: VBoxContainer
var links_list: VBoxContainer
var suspects_list: VBoxContainer
var checklist_box: VBoxContainer
var status_label: Label
var transmit_btn: Button
var backup_btn: Button
var links_title: Label

func setup(game_node: Node) -> void:
	game = game_node
	visible = false
	theme = UIKit.make_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -550
	offset_right = 550
	offset_top = -305
	offset_bottom = 305
	custom_minimum_size = Vector2(1100, 610)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	head.add_child(UIKit.label("EVIDENCE BOARD", 30, UIKit.CREAM, "display"))
	var sub := UIKit.label("COMPARE TWO RECORDS · BUILD CORROBORATION · NAME A SUSPECT", 15, UIKit.AMBER, "heading")
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	var close := UIKit.button("CLOSE  ✕", false, 40)
	close.custom_minimum_size = Vector2(110, 40)
	close.pressed.connect(func(): close_board())
	head.add_child(close)
	root.add_child(UIKit.divider())
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	# --- evidence list ---
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	left.add_child(UIKit.label("LOGGED EVIDENCE", 15, UIKit.AMBER, "heading"))
	evidence_list = VBoxContainer.new()
	evidence_list.add_theme_constant_override("separation", 4)
	left.add_child(_scroll(evidence_list, 470))
	# --- middle: detail + comparison ---
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)
	cols.add_child(mid)
	mid.add_child(UIKit.label("REVIEW", 15, UIKit.AMBER, "heading"))
	detail_box = VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", 4)
	mid.add_child(detail_box)
	mid.add_child(UIKit.divider())
	mid.add_child(UIKit.label("COMPARISON", 15, UIKit.AMBER, "heading"))
	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 8)
	mid.add_child(slots_row)
	var sa := PanelContainer.new()
	sa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sa.add_theme_stylebox_override("panel", UIKit.style(Color("10171c"), UIKit.BORDER, 4, 8))
	slot_a = UIKit.wrapped("A — select an item", 14, UIKit.MUTED, "body")
	sa.add_child(slot_a)
	slots_row.add_child(sa)
	var sb := PanelContainer.new()
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.add_theme_stylebox_override("panel", UIKit.style(Color("10171c"), UIKit.BORDER, 4, 8))
	slot_b = UIKit.wrapped("B — select a second item", 14, UIKit.MUTED, "body")
	sb.add_child(slot_b)
	slots_row.add_child(sb)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	mid.add_child(btns)
	compare_btn = UIKit.button("COMPARE A ↔ B", true, 42)
	compare_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compare_btn.pressed.connect(_compare_selected)
	btns.add_child(compare_btn)
	clear_btn = UIKit.button("CLEAR", false, 42)
	clear_btn.custom_minimum_size = Vector2(86, 42)
	clear_btn.pressed.connect(_clear_selection)
	btns.add_child(clear_btn)
	result_box = VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 4)
	mid.add_child(result_box)
	links_title = UIKit.label("ESTABLISHED LINKS (0)", 15, UIKit.AMBER, "heading")
	mid.add_child(links_title)
	links_list = VBoxContainer.new()
	links_list.add_theme_constant_override("separation", 3)
	mid.add_child(_scroll(links_list, 110))
	# --- right: case file ---
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(310, 0)
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	right.add_child(UIKit.label("CASE FILE · 24-117", 15, UIKit.AMBER, "heading"))
	right.add_child(UIKit.label("Who is the suspect?", 14, UIKit.MUTED, "body"))
	suspects_list = VBoxContainer.new()
	suspects_list.add_theme_constant_override("separation", 4)
	right.add_child(suspects_list)
	right.add_child(UIKit.divider())
	checklist_box = VBoxContainer.new()
	checklist_box.add_theme_constant_override("separation", 2)
	right.add_child(checklist_box)
	status_label = UIKit.wrapped("", 14, UIKit.TEXT, "body")
	right.add_child(status_label)
	transmit_btn = UIKit.button("TRANSMIT CASE FILE", true, 46)
	transmit_btn.pressed.connect(_transmit)
	right.add_child(transmit_btn)
	backup_btn = UIKit.button("REQUEST TACTICAL BACKUP", true, 46)
	backup_btn.pressed.connect(_request_backup)
	right.add_child(backup_btn)

func _scroll(content: Control, min_h: float) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, min_h)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return sc

func open_board() -> void:
	visible = true
	result_rule = {}
	result_text = ""
	result_relation = ""
	refresh()

func close_board() -> void:
	visible = false
	if game and game.has_method("on_modal_closed"):
		game.on_modal_closed()

func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

func _on_evidence_clicked(id: String) -> void:
	if selected_a == id:
		selected_a = ""
	elif selected_a == "":
		selected_a = id
	elif selected_b == id:
		selected_b = ""
	elif selected_b == "":
		selected_b = id
	else:
		selected_a = selected_b
		selected_b = id
	AudioManager.play_ui()
	refresh()

func _clear_selection() -> void:
	selected_a = ""
	selected_b = ""
	result_rule = {}
	result_text = ""
	result_relation = ""
	refresh()

func _compare_selected() -> void:
	if selected_a == "" or selected_b == "":
		return
	var res: Dictionary = GameState.compare(selected_a, selected_b)
	result_rule = res.get("rule", {})
	result_text = str(res.get("text", ""))
	result_relation = str(res.get("relation", ""))
	if bool(res.get("has_rule", false)):
		if result_relation == "contradicts":
			AudioManager.play_sfx("alert")
		else:
			AudioManager.play_sfx("link")
		if bool(res.get("is_new", false)):
			var title := "CONTRADICTION FOUND" if result_relation == "contradicts" else "LINK ESTABLISHED"
			GameState.emit_signal("notify", title, result_text, "link" if result_relation != "contradicts" else "alert")
	else:
		AudioManager.play_sfx("error")
	refresh()

func _transmit() -> void:
	if GameState.suspect == "":
		status_label.text = "Name a suspect before transmitting."
		AudioManager.play_sfx("error")
		return
	if bool(GameState.flags.get("caseTransmitted", false)):
		return
	var outcome: String = GameState.transmit_case()
	if outcome == "accepted":
		AudioManager.play_sfx("link")
		refresh()
	elif outcome == "B" or outcome == "C":
		AudioManager.play_sfx("error")
		if game and game.has_method("trigger_ending"):
			game.trigger_ending(outcome)

func _request_backup() -> void:
	if GameState.request_backup():
		AudioManager.play_sfx("alert")
		refresh()

func refresh() -> void:
	_refresh_list()
	_refresh_detail()
	_refresh_result()
	_refresh_links()
	_refresh_suspects()
	_refresh_checklist()

func _refresh_list() -> void:
	_clear(evidence_list)
	var any := false
	for id in GameState.evidence_order:
		var ev: Dictionary = GameState.evidence.get(str(id), {})
		if ev.is_empty() or not bool(ev.get("discovered", false)):
			continue
		any = true
		var eid := str(id)
		var b := Button.new()
		var tag := ""
		if eid == selected_a:
			tag = "[A] "
		elif eid == selected_b:
			tag = "[B] "
		b.text = tag + str(ev.get("title", eid))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, 44)
		if eid == selected_a or eid == selected_b:
			b.add_theme_stylebox_override("normal", UIKit.style(Color("2a343c"), UIKit.AMBER, 4, 10))
			b.add_theme_color_override("font_color", UIKit.AMBER_BRIGHT)
		b.pressed.connect(func(): _on_evidence_clicked(eid))
		evidence_list.add_child(b)
	if not any:
		evidence_list.add_child(UIKit.wrapped("No evidence logged yet. Inspect the case file in Police HQ, photograph documents, and talk to witnesses.", 14, UIKit.MUTED, "body"))

func _refresh_detail() -> void:
	_clear(detail_box)
	var focus := selected_b if selected_b != "" else selected_a
	if focus == "":
		detail_box.add_child(UIKit.wrapped("Select a piece of evidence to review it. Choose a second item to test whether the two records connect.", 14, UIKit.MUTED, "body"))
		return
	var ev: Dictionary = GameState.evidence.get(focus, {})
	detail_box.add_child(UIKit.wrapped(str(ev.get("title", focus)), 20, UIKit.CREAM, "heading"))
	detail_box.add_child(UIKit.wrapped("%s · %s" % [str(ev.get("kind", "")).to_upper(), str(ev.get("source", ""))], 13, UIKit.AMBER, "sub"))
	var meta := []
	if str(ev.get("location", "")) != "":
		meta.append(str(ev["location"]))
	if str(ev.get("timestamp", "")) != "":
		meta.append(str(ev["timestamp"]))
	if meta.size() > 0:
		detail_box.add_child(UIKit.wrapped(" · ".join(meta), 13, UIKit.MUTED, "body"))
	detail_box.add_child(UIKit.wrapped(str(ev.get("summary", "")), 14, UIKit.TEXT, "body"))
	var pinned: Array = GameState.notebook.get("pinned", [])
	var pin := UIKit.button("UNPIN FROM NOTEBOOK" if pinned.has(focus) else "PIN TO NOTEBOOK", false, 36)
	pin.custom_minimum_size = Vector2(200, 36)
	pin.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pin.pressed.connect(func():
		GameState.toggle_pin(focus)
		AudioManager.play_ui()
		refresh())
	detail_box.add_child(pin)

func _refresh_result() -> void:
	_clear(result_box)
	var a_ev: Dictionary = GameState.evidence.get(selected_a, {})
	var b_ev: Dictionary = GameState.evidence.get(selected_b, {})
	slot_a.text = ("A — " + str(a_ev.get("title", ""))) if selected_a != "" else "A — select an item"
	slot_b.text = ("B — " + str(b_ev.get("title", ""))) if selected_b != "" else "B — select a second item"
	slot_a.add_theme_color_override("font_color", UIKit.CREAM if selected_a != "" else UIKit.MUTED)
	slot_b.add_theme_color_override("font_color", UIKit.CREAM if selected_b != "" else UIKit.MUTED)
	compare_btn.disabled = selected_a == "" or selected_b == ""
	clear_btn.disabled = selected_a == "" and selected_b == ""
	if result_text == "":
		return
	var head := "NO CLEAR CONNECTION"
	var col := UIKit.MUTED
	if not result_rule.is_empty():
		if result_relation == "contradicts":
			head = "CONTRADICTION"
			col = UIKit.DANGER
		else:
			head = "LINK"
			col = UIKit.GOOD
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.style(Color("10171c"), Color(col.r, col.g, col.b, 0.6), 4, 10))
	var v := VBoxContainer.new()
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	top.add_child(UIKit.label(head, 16, col, "heading"))
	if not result_rule.is_empty():
		var src := str(result_rule.get("sourceLabel", ""))
		if src != "":
			var sl := UIKit.label("CORROBORATED BY: " + src.to_upper(), 12, UIKit.MUTED, "sub")
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(sl)
	v.add_child(UIKit.wrapped(result_text, 15, UIKit.CREAM, "body"))
	result_box.add_child(card)

func _refresh_links() -> void:
	_clear(links_list)
	var rules := GameState.discovered_rules()
	links_title.text = "ESTABLISHED LINKS (%d)" % rules.size()
	if rules.is_empty():
		links_list.add_child(UIKit.wrapped("No links established yet.", 14, UIKit.MUTED, "body"))
		return
	for r in rules:
		var col := UIKit.DANGER if str(r.get("relation", "")) == "contradicts" else UIKit.GOOD
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var tag := UIKit.label("CONTRADICTS" if str(r.get("relation", "")) == "contradicts" else "SUPPORTS", 12, col, "heading")
		tag.custom_minimum_size = Vector2(88, 0)
		tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(tag)
		row.add_child(UIKit.wrapped(str(r.get("text", "")), 13, UIKit.TEXT, "body"))
		links_list.add_child(row)

func _refresh_suspects() -> void:
	_clear(suspects_list)
	for sid in GameState.suspects:
		var c: Dictionary = GameState.characters.get(str(sid), {})
		var b := Button.new()
		b.text = str(c.get("name", sid))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		if GameState.suspect == str(sid):
			b.add_theme_stylebox_override("normal", UIKit.style(Color("2a343c"), UIKit.AMBER, 4, 10))
			b.add_theme_color_override("font_color", UIKit.AMBER_BRIGHT)
		b.pressed.connect(func():
			GameState.set_suspect(str(sid))
			AudioManager.play_ui()
			refresh())
		suspects_list.add_child(b)
	if GameState.suspect != "":
		var clear := UIKit.button("Clear named suspect", false, 34)
		clear.pressed.connect(func():
			GameState.set_suspect("")
			refresh())
		suspects_list.add_child(clear)

func _check_row(text: String, ok: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UIKit.label("✓" if ok else "✗", 15, UIKit.GOOD if ok else UIKit.DANGER, "body_m"))
	row.add_child(UIKit.wrapped(text, 14, UIKit.TEXT if ok else UIKit.MUTED, "body"))
	checklist_box.add_child(row)

func _refresh_checklist() -> void:
	_clear(checklist_box)
	var c: Dictionary = GameState.case_checklist()
	var sname := "none"
	if GameState.suspect != "":
		sname = str(GameState.characters.get(GameState.suspect, {}).get("name", GameState.suspect))
	checklist_box.add_child(UIKit.wrapped("Named suspect: " + sname, 14, UIKit.CREAM, "body_m"))
	_check_row("Suspect is Gaku Yashiro", bool(c.suspect_gaku))
	_check_row("Core links against suspect: %d / 3" % int(c.core_links), int(c.core_links) >= 3)
	_check_row("Independent sources: %d / 3" % int(c.sources), int(c.sources) >= 3)
	_check_row("At least one contradiction: %d" % int(c.contradictions), int(c.contradictions) >= 1)
	_check_row("Pump Room 2 trace evidence logged", bool(c.has_pump))
	_check_row("Case file not compromised", not bool(c.compromised))
	var transmitted := bool(GameState.flags.get("caseTransmitted", false))
	var backed_up := bool(GameState.flags.get("backupOrdered", false))
	if bool(c.compromised):
		status_label.text = "The investigation is compromised. Gaku has the case file. Any accusation will fail."
		status_label.add_theme_color_override("font_color", UIKit.DANGER)
	elif backed_up:
		status_label.text = "Tactical backup is moving on Pump Station 9. Get there now — Kayo is behind the pump room gate."
		status_label.add_theme_color_override("font_color", UIKit.GOOD)
	elif transmitted:
		status_label.text = "The duty desk accepted the file. Request tactical backup, then go to Pump Station 9 before Gaku moves Kayo."
		status_label.add_theme_color_override("font_color", UIKit.AMBER_BRIGHT)
	elif GameState.valid_case():
		status_label.text = "The case holds. Transmit it to the duty desk."
		status_label.add_theme_color_override("font_color", UIKit.GOOD)
	else:
		status_label.text = "The case does not hold yet. A conclusion needs independent records that corroborate each other."
		status_label.add_theme_color_override("font_color", UIKit.TEXT)
	transmit_btn.disabled = GameState.suspect == "" or transmitted or bool(c.compromised)
	backup_btn.visible = transmitted and not backed_up and GameState.valid_case()
