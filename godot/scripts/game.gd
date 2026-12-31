extends Node3D

@onready var player = null
var world: Node3D
var ui: CanvasLayer
var hud: Control
var time_label: Label
var district_label: Label
var prompt_label: Label
var toast_label: Label
var dialogue_panel: Control
var speaker_label: Label
var text_label: Label
var choices_box: VBoxContainer
var notebook_panel: Control
var evidence_panel: Control
var pause_panel: Control
var settings_panel: Control
var ending_panel: Control

var dialogue_active := false
var current_tree := {}
var current_node_id := ""
var current_npc := ""
var mobile_joy_touch := -1
var mobile_cam_touch := -1
var mobile_joy_center := Vector2.ZERO
var mobile_joy_radius := 80.0

func _ready() -> void:
	add_to_group("game")
	build_world()
	build_ui()
	# player
	var ps = load("res://scenes/player.tscn")
	player = ps.instantiate()
	add_child(player)
	var start = GameState.player_start
	player.global_position = Vector3(float(start.get("x",0)), 0, float(start.get("z",0)))
	GameState.started = true
	GameState.time_changed.connect(_on_time_changed)
	get_viewport().size_changed.connect(_update_mobile_layout)
	_update_mobile_layout()

func build_world() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	var builder = Node3D.new()
	builder.set_script(load("res://scripts/world_builder.gd"))
	world.add_child(builder)

func build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	# HUD
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(hud)
	time_label = Label.new()
	time_label.position = Vector2(20,20)
	time_label.text = "08:00"
	hud.add_child(time_label)
	district_label = Label.new()
	district_label.position = Vector2(20,45)
	district_label.text = "Central"
	hud.add_child(district_label)
	prompt_label = Label.new()
	prompt_label.position = Vector2(20, 70)
	prompt_label.text = ""
	hud.add_child(prompt_label)
	toast_label = Label.new()
	toast_label.position = Vector2(20, 100)
	toast_label.text = ""
	hud.add_child(toast_label)
	# buttons
	var notebook_btn = Button.new()
	notebook_btn.text = "Notebook"
	notebook_btn.position = Vector2(20, 130)
	notebook_btn.pressed.connect(func(): toggle_notebook())
	hud.add_child(notebook_btn)
	var board_btn = Button.new()
	board_btn.text = "Evidence"
	board_btn.position = Vector2(120, 130)
	board_btn.pressed.connect(func(): toggle_evidence())
	hud.add_child(board_btn)
	var pause_btn = Button.new()
	pause_btn.text = "Pause"
	pause_btn.position = Vector2(220, 130)
	pause_btn.pressed.connect(func(): toggle_pause())
	hud.add_child(pause_btn)

	# Dialogue panel
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_top = -220
	dialogue_panel.visible = false
	ui.add_child(dialogue_panel)
	var vbox = VBoxContainer.new()
	dialogue_panel.add_child(vbox)
	speaker_label = Label.new()
	speaker_label.text = ""
	vbox.add_child(speaker_label)
	text_label = Label.new()
	text_label.text = ""
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(text_label)
	choices_box = VBoxContainer.new()
	vbox.add_child(choices_box)

	# Notebook panel
	notebook_panel = PanelContainer.new()
	notebook_panel.set_anchors_preset(Control.PRESET_CENTER)
	notebook_panel.custom_minimum_size = Vector2(700, 500)
	notebook_panel.visible = false
	ui.add_child(notebook_panel)
	build_notebook_ui(notebook_panel)

	# Evidence panel
	evidence_panel = PanelContainer.new()
	evidence_panel.set_anchors_preset(Control.PRESET_CENTER)
	evidence_panel.custom_minimum_size = Vector2(700, 500)
	evidence_panel.visible = false
	ui.add_child(evidence_panel)
	build_evidence_ui(evidence_panel)

	# Pause panel
	pause_panel = PanelContainer.new()
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.custom_minimum_size = Vector2(320, 300)
	pause_panel.visible = false
	ui.add_child(pause_panel)
	var pv = VBoxContainer.new()
	pause_panel.add_child(pv)
	var t = Label.new(); t.text = "Paused"; pv.add_child(t)
	var b1 = Button.new(); b1.text="Resume"; b1.pressed.connect(func(): toggle_pause()); pv.add_child(b1)
	var b2 = Button.new(); b2.text="Save"; b2.pressed.connect(func(): SaveManager.save(); toast("Saved")); pv.add_child(b2)
	var b3 = Button.new(); b3.text="Load"; b3.pressed.connect(func(): if SaveManager.load(): SceneManager.change_scene("res://scenes/game.tscn")); pv.add_child(b3)
	var b4 = Button.new(); b4.text="Settings"; b4.pressed.connect(func(): settings_panel.visible = true); pv.add_child(b4)
	var b5 = Button.new(); b5.text="Main Menu"; b5.pressed.connect(func(): SceneManager.change_scene("res://scenes/main_menu.tscn")); pv.add_child(b5)

	# Settings panel
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.custom_minimum_size = Vector2(400, 300)
	settings_panel.visible = false
	ui.add_child(settings_panel)
	var sv = VBoxContainer.new()
	settings_panel.add_child(sv)
	var sl = Label.new(); sl.text="Settings"; sv.add_child(sl)
	for name in ["Resolution Scale","Shadows","View Distance"]:
		var h = HBoxContainer.new()
		var l = Label.new(); l.text = name; h.add_child(l)
		var sld = HSlider.new(); sld.min_value=0.5; sld.max_value=1.5; sld.value=1.0; h.add_child(sld)
		sv.add_child(h)
	var close = Button.new(); close.text="Close"; close.pressed.connect(func(): settings_panel.visible=false); sv.add_child(close)

	# Ending panel
	ending_panel = PanelContainer.new()
	ending_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ending_panel.visible = false
	ui.add_child(ending_panel)
	var ev = VBoxContainer.new()
	ending_panel.add_child(ev)
	var el = Label.new(); el.text=""; el.name="EndingLabel"
	ev.add_child(el)
	var eb = Button.new(); eb.text="Return to Menu"; eb.pressed.connect(func(): SceneManager.change_scene("res://scenes/main_menu.tscn"))
	ev.add_child(eb)

func _update_mobile_layout() -> void:
	var vp = get_viewport().get_visible_rect().size
	mobile_joy_center = Vector2(120, vp.y - 120)

func _input(event: InputEvent) -> void:
	if GameState.input_locked or GameState.paused:
		return
	var vp = get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vp.x * 0.5 and mobile_joy_touch == -1:
				mobile_joy_touch = event.index
			elif mobile_cam_touch == -1:
				mobile_cam_touch = event.index
		else:
			if event.index == mobile_joy_touch:
				mobile_joy_touch = -1
				if player: player.set_mobile_joystick(Vector2.ZERO)
			if event.index == mobile_cam_touch:
				mobile_cam_touch = -1
	elif event is InputEventScreenDrag:
		if event.index == mobile_joy_touch and player:
			var v = event.position - mobile_joy_center
			v = v.limit_length(mobile_joy_radius) / mobile_joy_radius
			player.set_mobile_joystick(v)
		elif event.index == mobile_cam_touch and player:
			player.add_mobile_camera(event.relative)

func _process(delta: float) -> void:
	if GameState.paused or ending_active:
		return
	if GameState.started and not dialogue_active:
		GameState.time_minutes += delta * GameState.minutes_per_second
	# update HUD
	update_hud()
	# time events
	check_time_events()
	# interaction prompt
	if player and player.interaction_target:
		prompt_label.text = "E: Interact"
	else:
		prompt_label.text = ""
	# ending check
	if GameState.ending == "" and GameState.time_minutes >= GameState.deadline_minutes:
		GameState.ending = "B"
	if GameState.ending != "" and not ending_active:
		trigger_ending(GameState.ending)
	# dialogue context refresh
	if dialogue_active:
		pass

func update_hud() -> void:
	var m = GameState.time_minutes
	var hh = int(m / 60) % 24
	var mm = int(m) % 60
	time_label.text = "%02d:%02d" % [hh, mm]
	district_label.text = GameState.current_district.capitalize()
	# update current district based on player pos
	if player:
		var p = player.global_position
		GameState.current_district = district_for(p)
		GameState.current_zone = GameState.current_district

func district_for(p: Vector3) -> String:
	if p.x < -60: return "records"
	if p.x > 60: return "transit"
	if p.z > 60: return "residential"
	if p.z < -60: return "industrial"
	return "central"

func check_time_events() -> void:
	for e in GameState.time_events:
		if not e.get("fired", false) and GameState.time_minutes >= float(e.minute):
			e["fired"] = true
			toast(str(e.get("title","")) + ": " + str(e.get("body","")))

func toast(text: String) -> void:
	toast_label.text = text
	# clear after 4 sec via timer
	var t = get_tree().create_timer(4.0)
	t.timeout.connect(func(): if toast_label.text == text: toast_label.text = "")

func toggle_notebook() -> void:
	notebook_panel.visible = not notebook_panel.visible
	if notebook_panel.visible:
		refresh_notebook()

func toggle_evidence() -> void:
	evidence_panel.visible = not evidence_panel.visible
	if evidence_panel.visible:
		refresh_evidence()

func toggle_pause() -> void:
	GameState.paused = not GameState.paused
	pause_panel.visible = GameState.paused

func start_dialogue(npc_id: String) -> void:
	if dialogue_active:
		return
	current_npc = npc_id
	GameState.dialogue_context = GameState.build_dialogue_context()
	current_tree = DialogueManager.get_dialogue_tree(npc_id, GameState.dialogue_context)
	current_node_id = str(current_tree.get("start", "end"))
	dialogue_active = true
	dialogue_panel.visible = true
	GameState.input_locked = true
	show_dialogue_node()

func show_dialogue_node() -> void:
	var nodes = current_tree.get("nodes", {})
	var node = nodes.get(current_node_id, {})
	speaker_label.text = str(node.get("speaker", current_npc))
	text_label.text = str(node.get("text", ""))
	# apply effect
	var eff = node.get("effect", null)
	if typeof(eff) == TYPE_DICTIONARY:
		apply_effect(eff)
	# choices
	for c in choices_box.get_children():
		c.queue_free()
	var choices = node.get("choices", [])
	var visible_choices: Array = []
	for ch in choices:
		var cond = ch.get("cond", null)
		if cond == null or DialogueManager.eval_cond(cond, GameState.build_dialogue_context()):
			visible_choices.append(ch)
	if visible_choices.is_empty():
		if node.get("end", false):
			var btn = Button.new()
			btn.text = "End"
			btn.pressed.connect(func(): end_dialogue())
			choices_box.add_child(btn)
		elif node.has("next"):
			var btn = Button.new()
			btn.text = "Continue"
			btn.pressed.connect(func(): goto_node(str(node.get("next"))))
			choices_box.add_child(btn)
		else:
			var btn = Button.new()
			btn.text = "End"
			btn.pressed.connect(func(): end_dialogue())
			choices_box.add_child(btn)
	else:
		for ch in visible_choices:
			var btn = Button.new()
			btn.text = str(ch.get("text", "Continue"))
			var next_id = str(ch.get("next", "end"))
			btn.pressed.connect(func(): goto_node(next_id))
			choices_box.add_child(btn)

func goto_node(id: String) -> void:
	if id == "end":
		end_dialogue()
		return
	current_node_id = id
	show_dialogue_node()

func end_dialogue() -> void:
	dialogue_active = false
	dialogue_panel.visible = false
	GameState.input_locked = false
	current_tree = {}
	current_node_id = ""

func apply_effect(eff: Dictionary) -> void:
	for id in eff.get("evidence", []):
		GameState.discover_evidence(str(id))
	for id in eff.get("memory", []):
		GameState.discover_memory(str(id))
	var flags = eff.get("flags", {})
	if typeof(flags) == TYPE_DICTIONARY:
		for k in flags.keys():
			GameState.set_flag(str(k), flags[k])
	var trust = eff.get("trust", {})
	if typeof(trust) == TYPE_DICTIONARY:
		for k in trust.keys():
			GameState.adjust_trust(str(k), int(trust[k]))
	for n in eff.get("notifications", []):
		toast(str(n))

func trigger_ending(id: String) -> void:
	ending_active = true
	GameState.paused = true
	ending_panel.visible = true
	var lbl = ending_panel.get_node("VBoxContainer/EndingLabel") if false else null
	# find label
	for child in ending_panel.get_children():
		if child is VBoxContainer:
			for c in child.get_children():
				if c is Label:
					c.text = ending_text(id)
	AudioManager.play_loop_reset()

func ending_text(id: String) -> String:
	match id:
		"A": return "Ending A: True Resolution. You proved Gaku's guilt."
		"B": return "Ending B: Frame-up. Gaku frames Satoru. Life sentence."
		"C": return "Ending C: Partial Truth. The case remains incomplete."
		_: return "Ending."

func build_notebook_ui(panel: Control) -> void:
	var tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(680, 480)
	panel.add_child(tabs)
	# My Notes
	var mynotes = VBoxContainer.new()
	mynotes.name = "My Notes"
	tabs.add_child(mynotes)
	var input = LineEdit.new()
	input.placeholder_text = "Write a note..."
	mynotes.add_child(input)
	var addbtn = Button.new()
	addbtn.text = "Add Note"
	addbtn.pressed.connect(func():
		GameState.add_note(input.text, "my_notes")
		input.text = ""
		refresh_notebook()
	)
	mynotes.add_child(addbtn)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, 380)
	mynotes.add_child(scroll)
	var list = VBoxContainer.new()
	list.name = "NotesList"
	scroll.add_child(list)
	# People
	var people = VBoxContainer.new()
	people.name = "People"
	tabs.add_child(people)
	var pscroll = ScrollContainer.new(); pscroll.custom_minimum_size = Vector2(660,480); people.add_child(pscroll)
	var plist = VBoxContainer.new(); plist.name="PeopleList"; pscroll.add_child(plist)
	# Timeline
	var timeline = VBoxContainer.new(); timeline.name="Timeline"; tabs.add_child(timeline)
	var tscroll = ScrollContainer.new(); tscroll.custom_minimum_size=Vector2(660,480); timeline.add_child(tscroll)
	var tlist = VBoxContainer.new(); tlist.name="TimelineList"; tscroll.add_child(tlist)
	# Questions
	var questions = VBoxContainer.new(); questions.name="Questions"; tabs.add_child(questions)
	var qscroll = ScrollContainer.new(); qscroll.custom_minimum_size=Vector2(660,480); questions.add_child(qscroll)
	var qlist = VBoxContainer.new(); qlist.name="QuestionsList"; qscroll.add_child(qlist)
	# Pinned
	var pinned = VBoxContainer.new(); pinned.name="Pinned Notes"; tabs.add_child(pinned)
	var pinscroll = ScrollContainer.new(); pinscroll.custom_minimum_size=Vector2(660,480); pinned.add_child(pinscroll)
	var pinlist = VBoxContainer.new(); pinlist.name="PinnedList"; pinscroll.add_child(pinlist)

func refresh_notebook() -> void:
	# My Notes list
	var panel = notebook_panel
	var tabs = panel.get_child(0) as TabContainer
	# find list nodes by name recursively
	var notes_list = find_child_by_name(tabs, "NotesList")
	if notes_list:
		for c in notes_list.get_children(): c.queue_free()
		for n in GameState.notebook.get("my_notes", []):
			var l = Label.new()
			l.text = "- " + str(n.get("text",""))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			notes_list.add_child(l)
	var people_list = find_child_by_name(tabs, "PeopleList")
	if people_list:
		for c in people_list.get_children(): c.queue_free()
		for id in GameState.characters.keys():
			var c = GameState.characters[id]
			var l = Label.new()
			l.text = str(c.get("name",id)) + " | trust: " + str(GameState.trust.get(id,0))
			people_list.add_child(l)
	var timeline_list = find_child_by_name(tabs, "TimelineList")
	if timeline_list:
		for c in timeline_list.get_children(): c.queue_free()
		var evs = []
		for id in GameState.evidence.keys():
			if GameState.evidence[id].discovered:
				evs.append(GameState.evidence[id])
		evs.sort_custom(func(a,b): return a.discovered_at < b.discovered_at)
		for e in evs:
			var l = Label.new()
			l.text = "%02d:%02d - %s" % [int(e.discovered_at/60)%24, int(e.discovered_at)%60, e.title]
			timeline_list.add_child(l)
	var questions_list = find_child_by_name(tabs, "QuestionsList")
	if questions_list:
		for c in questions_list.get_children(): c.queue_free()
		for q in GameState.leads:
			var l = Label.new()
			l.text = "- " + str(q.get("title","")) + ": " + str(q.get("body",""))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			questions_list.add_child(l)
	var pinned_list = find_child_by_name(tabs, "PinnedList")
	if pinned_list:
		for c in pinned_list.get_children(): c.queue_free()
		for n in GameState.notebook.get("pinned", []):
			var l = Label.new()
			l.text = "- " + str(n.get("text",""))
			pinned_list.add_child(l)

func find_child_by_name(node: Node, name: String) -> Node:
	if node.name == name:
		return node
	for c in node.get_children():
		var r = find_child_by_name(c, name)
		if r: return r
	return null

func build_evidence_ui(panel: Control) -> void:
	var vbox = VBoxContainer.new()
	panel.add_child(vbox)
	var title = Label.new(); title.text = "Evidence Board"; vbox.add_child(title)
	var scroll = ScrollContainer.new(); scroll.custom_minimum_size = Vector2(680,460); vbox.add_child(scroll)
	var list = VBoxContainer.new(); list.name = "EvidenceList"; scroll.add_child(list)

func refresh_evidence() -> void:
	var list = find_child_by_name(evidence_panel, "EvidenceList")
	if not list: return
	for c in list.get_children(): c.queue_free()
	for id in GameState.evidence.keys():
		var e = GameState.evidence[id]
		if not e.discovered: continue
		var l = Label.new()
		l.text = str(e.title) + " [" + str(e.reliability) + "]"
		list.add_child(l)
		var s = Label.new()
		s.text = "   " + str(e.summary)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(s)
	# connections
	var conn = Label.new()
	conn.text = "Links: " + str(GameState.link_rules.size())
	list.add_child(conn)

func show_pickup(id: String) -> void:
	var e = GameState.evidence.get(id, {})
	toast("Evidence: " + str(e.get("title", id)))
func _on_time_changed(_m: float) -> void:
	pass