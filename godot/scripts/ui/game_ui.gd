extends CanvasLayer

## In-game presentation layer: HUD, dialogue, inspection, notebook, evidence
## board, map, pause/settings, rewind and ending screens, touch controls.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const NotebookUI = preload("res://scripts/ui/notebook_ui.gd")
const BoardUI = preload("res://scripts/ui/board_ui.gd")
const MapUI = preload("res://scripts/ui/map_ui.gd")

class Joystick extends Control:
	var knob := Vector2.ZERO
	var active := false
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 72.0, Color(0.08, 0.11, 0.14, 0.55))
		draw_arc(c, 72.0, 0.0, TAU, 48, Color(0.84, 0.63, 0.25, 0.55), 2.5)
		draw_arc(c, 40.0, 0.0, TAU, 32, Color(0.84, 0.63, 0.25, 0.22), 1.5)
		var kp := c + knob * 44.0
		draw_circle(kp, 28.0, Color(0.84, 0.63, 0.25, 0.85 if active else 0.6))
		draw_circle(kp, 18.0, Color(0.09, 0.07, 0.03, 0.35))

var game: Node = null
var root: Control
var hud: Control
var status_panel: PanelContainer
var time_label: Label
var day_label: Label
var loop_label: Label
var deadline_label: Label
var district_label: Label
var location_label: Label
var objective_label: Label
var prompt_panel: PanelContainer
var prompt_key: Label
var prompt_label: Label
var prompt_sub: Label
var toast_box: VBoxContainer
var letter_top: ColorRect
var letter_bottom: ColorRect
var joystick: Joystick
var touch_controls: Control
var interact_btn: Button
var sprint_btn: Button
var camera_hint: Label
var fade_rect: ColorRect
# dialogue
var dialogue_layer: Control
var dialogue_panel: PanelContainer
var speaker_name: Label
var speaker_role: Label
var text_label: Label
var choices_box: VBoxContainer
var continue_row: HBoxContainer
var continue_hint: Label
var continue_btn: Button
var revealing := false
var reveal_chars := 0.0
var blip_timer := 0.0
var has_choices := false
# inspect
var inspect_layer: Control
var inspect_title: Label
var inspect_sub: Label
var inspect_desc: Label
var inspect_text: Label
var inspect_status: Label
var inspect_primary: Button
var inspect_close: Button
var inspect_data: Dictionary = {}
# modals
var notebook_ui: PanelContainer
var board_ui: PanelContainer
var map_ui: PanelContainer
var pause_panel: PanelContainer
var settings_panel: PanelContainer
var rewind_panel: Control
var rewind_text: Label
var rewind_loop: Label
var ending_panel: Control
var ending_kicker: Label
var ending_title: Label
var ending_paragraphs: VBoxContainer
var ending_stats: Label
var touch_mode := false
var slider_labels := {}

func setup(game_node: Node) -> void:
	game = game_node
	layer = 10
	_build_root()
	_build_hud()
	_build_dialogue()
	_build_inspect()
	_build_modals()
	_build_pause()
	_build_settings()
	_build_rewind()
	_build_ending()
	_build_fade()
	_build_touch()
	touch_mode = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or AudioManager.show_touch
	set_touch_visible(touch_mode)

func _build_root() -> void:
	root = Control.new()
	root.name = "UIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UIKit.make_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

# ---------------------------------- HUD ----------------------------------

func _build_hud() -> void:
	hud = Control.new()
	hud.name = "HUD"
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	# Status card (top left).
	status_panel = PanelContainer.new()
	status_panel.add_theme_stylebox_override("panel", UIKit.style(Color(0.06, 0.09, 0.11, 0.86), Color(0.83, 0.63, 0.25, 0.35), 6, 14))
	status_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	status_panel.offset_left = 18
	status_panel.offset_top = 16
	status_panel.offset_right = 380
	status_panel.offset_bottom = 190
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(status_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 3)
	status_panel.add_child(sv)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	sv.add_child(top)
	time_label = UIKit.label("08:00", 38, UIKit.CREAM, "display")
	top.add_child(time_label)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(tv)
	day_label = UIKit.label("DAY 1 · TODAY", 14, UIKit.AMBER, "heading")
	tv.add_child(day_label)
	loop_label = UIKit.label("LOOP 1", 14, UIKit.MUTED, "sub")
	tv.add_child(loop_label)
	deadline_label = UIKit.label("24h 00m to deadline", 15, UIKit.AMBER, "sub")
	sv.add_child(deadline_label)
	sv.add_child(UIKit.divider())
	district_label = UIKit.label("CENTRAL DISTRICT", 15, UIKit.AMBER, "heading")
	sv.add_child(district_label)
	location_label = UIKit.label("Veyra", 22, UIKit.CREAM, "heading")
	sv.add_child(location_label)
	objective_label = UIKit.wrapped("", 14, UIKit.TEXT, "body")
	objective_label.custom_minimum_size = Vector2(330, 0)
	sv.add_child(objective_label)
	# Top-right buttons.
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	btns.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btns.offset_left = -520
	btns.offset_right = -16
	btns.offset_top = 16
	btns.offset_bottom = 62
	btns.alignment = BoxContainer.ALIGNMENT_END
	hud.add_child(btns)
	for spec in [["NOTEBOOK", "notebook"], ["EVIDENCE", "board"], ["MAP", "map"], ["MENU", "pause"]]:
		var b := UIKit.button(str(spec[0]), false, 44)
		b.custom_minimum_size = Vector2(112, 44)
		var act := str(spec[1])
		b.pressed.connect(func(): _on_top_button(act))
		btns.add_child(b)
	# Interaction prompt (bottom left).
	prompt_panel = PanelContainer.new()
	prompt_panel.add_theme_stylebox_override("panel", UIKit.style(Color(0.06, 0.09, 0.11, 0.9), Color(0.83, 0.63, 0.25, 0.55), 6, 12))
	prompt_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	prompt_panel.offset_left = 24
	prompt_panel.offset_top = -150
	prompt_panel.offset_right = 460
	prompt_panel.offset_bottom = -92
	prompt_panel.visible = false
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(prompt_panel)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	prompt_panel.add_child(ph)
	var key_badge := PanelContainer.new()
	key_badge.add_theme_stylebox_override("panel", UIKit.style(UIKit.AMBER, UIKit.AMBER_BRIGHT, 5, 8))
	key_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prompt_key = UIKit.label("E", 20, Color("1b1408"), "display")
	key_badge.add_child(prompt_key)
	ph.add_child(key_badge)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	ph.add_child(pv)
	prompt_label = UIKit.label("", 21, UIKit.CREAM, "heading")
	pv.add_child(prompt_label)
	prompt_sub = UIKit.label("", 13, UIKit.MUTED, "body")
	pv.add_child(prompt_sub)
	# Toasts (top center).
	toast_box = VBoxContainer.new()
	toast_box.add_theme_constant_override("separation", 6)
	toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_box.offset_left = -260
	toast_box.offset_right = 260
	toast_box.offset_top = 16
	toast_box.offset_bottom = 200
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	hud.add_child(toast_box)
	# Cinematic letterbox bars.
	letter_top = ColorRect.new()
	letter_top.color = Color(0.02, 0.03, 0.04, 0.96)
	letter_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	letter_top.offset_bottom = 0
	letter_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(letter_top)
	letter_bottom = ColorRect.new()
	letter_bottom.color = Color(0.02, 0.03, 0.04, 0.96)
	letter_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	letter_bottom.offset_top = 0
	letter_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(letter_bottom)

func _on_top_button(act: String) -> void:
	if act == "notebook":
		game.toggle_notebook()
	elif act == "board":
		game.toggle_board()
	elif act == "map":
		game.toggle_map()
	elif act == "pause":
		game.toggle_pause()

func _build_touch() -> void:
	touch_controls = Control.new()
	touch_controls.name = "TouchControls"
	touch_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(touch_controls)
	joystick = Joystick.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 26
	joystick.offset_top = -196
	joystick.offset_right = 186
	joystick.offset_bottom = -36
	joystick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_controls.add_child(joystick)
	interact_btn = UIKit.button("TALK", true, 96)
	interact_btn.custom_minimum_size = Vector2(118, 96)
	interact_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	interact_btn.offset_left = -150
	interact_btn.offset_right = -32
	interact_btn.offset_top = -124
	interact_btn.offset_bottom = -28
	interact_btn.add_theme_font_size_override("font_size", 22)
	interact_btn.pressed.connect(func(): game.on_interact_pressed())
	touch_controls.add_child(interact_btn)
	sprint_btn = UIKit.button("SPRINT", false, 62)
	sprint_btn.custom_minimum_size = Vector2(118, 62)
	sprint_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sprint_btn.offset_left = -150
	sprint_btn.offset_right = -32
	sprint_btn.offset_top = -200
	sprint_btn.offset_bottom = -138
	sprint_btn.toggle_mode = true
	sprint_btn.toggled.connect(func(on): game.set_mobile_sprint(on))
	touch_controls.add_child(sprint_btn)
	camera_hint = UIKit.label("Drag the right side to look around", 13, Color(0.9, 0.88, 0.8, 0.65), "body")
	camera_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	camera_hint.offset_left = -280
	camera_hint.offset_right = -150
	camera_hint.offset_top = -236
	camera_hint.offset_bottom = -210
	camera_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	touch_controls.add_child(camera_hint)

func set_touch_visible(on: bool) -> void:
	touch_mode = on
	if touch_controls != null:
		touch_controls.visible = on
	if prompt_panel != null and on:
		prompt_panel.offset_left = 205
		prompt_panel.offset_right = 640
		prompt_panel.offset_top = -210
		prompt_panel.offset_bottom = -140
	else:
		if prompt_panel != null:
			prompt_panel.offset_left = 24
			prompt_panel.offset_right = 460
			prompt_panel.offset_top = -150
			prompt_panel.offset_bottom = -92

func set_joystick(v: Vector2, active: bool) -> void:
	if joystick != null:
		joystick.knob = v
		joystick.active = active
		joystick.queue_redraw()

func update_status(s: Dictionary) -> void:
	time_label.text = str(s.get("clock", "08:00"))
	loop_label.text = "LOOP %d" % int(s.get("loop", 1))
	deadline_label.text = str(s.get("deadline", ""))
	district_label.text = str(s.get("district", "")).to_upper()
	location_label.text = str(s.get("location", ""))
	objective_label.text = str(s.get("objective", ""))
	var m := float(s.get("minutes", 480.0))
	day_label.text = "NIGHT" if m >= 1140.0 else ("DUSK" if m >= 990.0 else "DAY 1 · TODAY")

func set_prompt(text: String, sub: String = "", key: String = "E") -> void:
	if text == "":
		prompt_panel.visible = false
		return
	prompt_panel.visible = true
	prompt_key.text = key
	prompt_label.text = text
	prompt_sub.text = sub

func toast(title: String, body: String, tone: String = "info") -> void:
	var col := UIKit.AMBER
	match tone:
		"alert": col = UIKit.DANGER
		"link": col = UIKit.GOOD
		"evidence": col = UIKit.AMBER_BRIGHT
		"memory": col = Color("b9a0d6")
		"weather": col = Color("8fb6c9")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.style(Color(0.06, 0.09, 0.11, 0.92), Color(col.r, col.g, col.b, 0.6), 5, 10, 1))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	card.add_child(v)
	v.add_child(UIKit.label(title.to_upper(), 15, col, "heading"))
	if body != "":
		v.add_child(UIKit.wrapped(body, 14, UIKit.TEXT, "body"))
	toast_box.add_child(card)
	while toast_box.get_child_count() > 4:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	card.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.2)
	tw.tween_interval(5.0)
	tw.tween_property(card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_discard_toast.bind(card))

func _discard_toast(card: Variant) -> void:
	if is_instance_valid(card):
		(card as Node).queue_free()

func set_letterbox(on: bool) -> void:
	var target := 64.0 if on else 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(letter_top, "offset_bottom", target, 0.25)
	tw.tween_property(letter_bottom, "offset_top", -target, 0.25)

# --------------------------------- dialogue -------------------------------

func _build_dialogue() -> void:
	dialogue_layer = Control.new()
	dialogue_layer.name = "Dialogue"
	dialogue_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialogue_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_layer.visible = false
	root.add_child(dialogue_layer)
	dialogue_panel = PanelContainer.new()
	dialogue_panel.add_theme_stylebox_override("panel", UIKit.style(Color(0.055, 0.08, 0.1, 0.95), Color(0.83, 0.63, 0.25, 0.55), 8, 20))
	dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_left = 56
	dialogue_panel.offset_right = -56
	dialogue_panel.offset_top = -246
	dialogue_panel.offset_bottom = -72
	dialogue_layer.add_child(dialogue_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	dialogue_panel.add_child(v)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 12)
	v.add_child(srow)
	speaker_name = UIKit.label("", 26, UIKit.AMBER_BRIGHT, "heading")
	srow.add_child(speaker_name)
	speaker_role = UIKit.label("", 14, UIKit.MUTED, "sub")
	speaker_role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(speaker_role)
	v.add_child(UIKit.divider())
	text_label = UIKit.wrapped("", 20, UIKit.CREAM, "body")
	text_label.custom_minimum_size = Vector2(0, 62)
	v.add_child(text_label)
	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 4)
	v.add_child(choices_box)
	continue_row = HBoxContainer.new()
	v.add_child(continue_row)
	continue_hint = UIKit.label("SPACE / TAP TO CONTINUE", 13, UIKit.MUTED, "sub")
	continue_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	continue_row.add_child(continue_hint)
	continue_btn = UIKit.button("CONTINUE ▸", false, 38)
	continue_btn.custom_minimum_size = Vector2(140, 38)
	continue_btn.pressed.connect(func(): game.on_dialogue_advance())
	continue_row.add_child(continue_btn)
	dialogue_panel.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if not has_choices:
				game.on_dialogue_advance())
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP

func show_dialogue(speaker: String, role: String, text: String, choices: Array, can_continue: bool) -> void:
	dialogue_layer.visible = true
	speaker_name.text = speaker.to_upper()
	speaker_role.text = role.to_upper()
	text_label.text = text
	text_label.visible_characters = 0
	revealing = true
	reveal_chars = 0.0
	blip_timer = 0.0
	has_choices = choices.size() > 0
	for c in choices_box.get_children():
		c.queue_free()
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var idx := i
		var text_line := str(ch.get("text", "Continue"))
		var b := UIKit.button(text_line, false, 44)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if str(ch.get("tone", "")) == "memory":
			b.add_theme_color_override("font_color", Color("c7b3e2"))
			b.add_theme_stylebox_override("normal", UIKit.style(Color("171a24"), Color("5f5380"), 5, 12))
		elif str(ch.get("tone", "")) == "hard":
			b.add_theme_color_override("font_color", UIKit.DANGER)
		elif str(ch.get("tone", "")) == "kind":
			b.add_theme_color_override("font_color", UIKit.GOOD)
		b.pressed.connect(func():
			if revealing:
				finish_reveal()
			AudioManager.play_ui()
			game.on_dialogue_choice(idx))
		choices_box.add_child(b)
	continue_row.visible = can_continue and not has_choices
	continue_hint.text = "SPACE / TAP TO CONTINUE" if not touch_mode else "TAP TO CONTINUE"

func hide_dialogue() -> void:
	dialogue_layer.visible = false
	revealing = false

func finish_reveal() -> void:
	if text_label == null:
		return
	text_label.visible_characters = -1
	revealing = false

func _process(delta: float) -> void:
	if revealing and text_label != null:
		reveal_chars += delta * 78.0
		var n := int(reveal_chars)
		text_label.visible_characters = n
		blip_timer -= delta
		if blip_timer <= 0.0:
			blip_timer = 0.075
			AudioManager.play_blip(0.85 + 0.25 * float((n / 3) % 4) / 3.0)
		if n >= text_label.text.length():
			finish_reveal()

# --------------------------------- inspect --------------------------------

func _build_inspect() -> void:
	inspect_layer = Control.new()
	inspect_layer.name = "Inspect"
	inspect_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	inspect_layer.visible = false
	root.add_child(inspect_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	inspect_layer.add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.style(Color("11181d"), Color(0.83, 0.63, 0.25, 0.5), 8, 24))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -400
	card.offset_right = 400
	card.offset_top = -300
	card.offset_bottom = 300
	inspect_layer.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	inspect_title = UIKit.label("", 30, UIKit.CREAM, "type")
	v.add_child(inspect_title)
	inspect_sub = UIKit.label("", 15, UIKit.AMBER, "heading")
	v.add_child(inspect_sub)
	v.add_child(UIKit.divider())
	inspect_desc = UIKit.wrapped("", 15, UIKit.MUTED, "body")
	v.add_child(inspect_desc)
	var quote := PanelContainer.new()
	quote.add_theme_stylebox_override("panel", UIKit.style(Color("0b1115"), UIKit.BORDER, 4, 16))
	quote.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(quote)
	var qs := ScrollContainer.new()
	qs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	qs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quote.add_child(qs)
	inspect_text = UIKit.wrapped("", 21, UIKit.CREAM, "hand")
	inspect_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qs.add_child(inspect_text)
	inspect_status = UIKit.label("", 15, UIKit.GOOD, "heading")
	v.add_child(inspect_status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	inspect_primary = UIKit.button("COLLECT", true, 50)
	inspect_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspect_primary.pressed.connect(func(): game.on_inspect_primary())
	row.add_child(inspect_primary)
	inspect_close = UIKit.button("CLOSE", false, 50)
	inspect_close.custom_minimum_size = Vector2(130, 50)
	inspect_close.pressed.connect(func(): game.close_inspect())
	row.add_child(inspect_close)

func show_inspect(data: Dictionary, collected: bool, primary_label: String, status: String) -> void:
	inspect_data = data
	inspect_layer.visible = true
	inspect_title.text = str(data.get("title", "Inspect"))
	inspect_sub.text = str(data.get("subtitle", "")).to_upper()
	inspect_desc.text = str(data.get("description", ""))
	inspect_text.text = str(data.get("collect_text", ""))
	inspect_primary.text = primary_label.to_upper()
	inspect_primary.disabled = collected
	inspect_status.text = status
	inspect_status.add_theme_color_override("font_color", UIKit.GOOD if collected else UIKit.MUTED)

func update_inspect(collected: bool, status: String, primary_label: String) -> void:
	inspect_primary.text = primary_label.to_upper()
	inspect_primary.disabled = collected
	inspect_status.text = status
	inspect_status.add_theme_color_override("font_color", UIKit.GOOD if collected else UIKit.MUTED)
	var tw := create_tween()
	tw.tween_property(inspect_layer, "modulate", Color(1.7, 1.6, 1.3, 1.0), 0.06)
	tw.tween_property(inspect_layer, "modulate", Color(1, 1, 1, 1), 0.18)

func hide_inspect() -> void:
	inspect_layer.visible = false

# --------------------------------- modals ---------------------------------

func _build_modals() -> void:
	notebook_ui = NotebookUI.new()
	notebook_ui.setup(game)
	root.add_child(notebook_ui)
	board_ui = BoardUI.new()
	board_ui.setup(game)
	root.add_child(board_ui)
	map_ui = MapUI.new()
	map_ui.setup(game)
	root.add_child(map_ui)

func _build_pause() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.offset_left = -190
	pause_panel.offset_right = 190
	pause_panel.offset_top = -240
	pause_panel.offset_bottom = 240
	pause_panel.visible = false
	pause_panel.add_theme_stylebox_override("panel", UIKit.style(Color(0.06, 0.09, 0.11, 0.97), Color(0.83, 0.63, 0.25, 0.55), 8, 22))
	root.add_child(pause_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pause_panel.add_child(v)
	v.add_child(UIKit.label("PAUSED", 34, UIKit.CREAM, "display"))
	v.add_child(UIKit.label("CASE 24-117 · VEYRA METROPOLITAN POLICE", 14, UIKit.AMBER, "heading"))
	v.add_child(UIKit.divider())
	for spec in [["RESUME", "resume"], ["SAVE GAME", "save"], ["LOAD GAME", "load"], ["SETTINGS", "settings"], ["MAIN MENU", "menu"]]:
		var b := UIKit.button(str(spec[0]), str(spec[1]) == "resume", 46)
		var act := str(spec[1])
		b.pressed.connect(func(): _on_pause_button(act))
		v.add_child(b)
	v.add_child(UIKit.wrapped("WASD / left stick move · Shift sprint · E / tap interact · F drive · Tab notebook · B board · M map · Esc pause", 12, UIKit.MUTED, "body"))

func _on_pause_button(act: String) -> void:
	AudioManager.play_ui()
	match act:
		"resume": game.toggle_pause()
		"save": game.save_game()
		"load": game.load_game()
		"settings": settings_panel.visible = true
		"menu": game.quit_to_menu()

func open_pause() -> void:
	pause_panel.visible = true

func close_pause() -> void:
	pause_panel.visible = false
	settings_panel.visible = false

func _build_settings() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -320
	settings_panel.offset_right = 320
	settings_panel.offset_top = -280
	settings_panel.offset_bottom = 280
	settings_panel.visible = false
	settings_panel.add_theme_stylebox_override("panel", UIKit.style(Color(0.06, 0.09, 0.11, 0.98), Color(0.83, 0.63, 0.25, 0.55), 8, 22))
	root.add_child(settings_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	settings_panel.add_child(v)
	v.add_child(UIKit.label("SETTINGS", 30, UIKit.CREAM, "display"))
	v.add_child(UIKit.divider())
	for spec in [["Master volume", "master", 0.0, 1.0], ["Music", "music", 0.0, 1.0], ["Ambience", "ambient", 0.0, 1.0], ["Sound effects", "sfx", 0.0, 1.0], ["Camera sensitivity", "sensitivity", 0.4, 2.0]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l := UIKit.label(str(spec[0]), 16, UIKit.TEXT, "body")
		l.custom_minimum_size = Vector2(190, 0)
		row.add_child(l)
		var s := HSlider.new()
		s.min_value = float(spec[2])
		s.max_value = float(spec[3])
		s.step = 0.05
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var key := str(spec[1])
		s.value = _get_setting(key)
		var val_l := UIKit.label("%.2f" % s.value, 14, UIKit.MUTED, "sub")
		val_l.custom_minimum_size = Vector2(48, 0)
		s.value_changed.connect(func(v2):
			_set_setting(key, v2)
			val_l.text = "%.2f" % v2)
		row.add_child(s)
		row.add_child(val_l)
		v.add_child(row)
	var inv := CheckBox.new()
	inv.text = "Invert camera Y"
	inv.button_pressed = AudioManager.invert_y
	inv.toggled.connect(func(on):
		AudioManager.invert_y = on
		AudioManager.save_settings())
	v.add_child(inv)
	var touch := CheckBox.new()
	touch.text = "Show touch controls"
	touch.button_pressed = touch_mode
	touch.toggled.connect(func(on):
		AudioManager.show_touch = on
		AudioManager.save_settings()
		set_touch_visible(on))
	v.add_child(touch)
	var close := UIKit.button("CLOSE", true, 46)
	close.pressed.connect(func(): settings_panel.visible = false)
	v.add_child(close)

func _get_setting(key: String) -> float:
	match key:
		"master": return AudioManager.master_volume
		"music": return AudioManager.music_volume
		"ambient": return AudioManager.ambient_volume
		"sfx": return AudioManager.sfx_volume
		"sensitivity": return AudioManager.sensitivity
	return 1.0

func _set_setting(key: String, val: float) -> void:
	match key:
		"master": AudioManager.master_volume = val
		"music": AudioManager.music_volume = val
		"ambient": AudioManager.ambient_volume = val
		"sfx": AudioManager.sfx_volume = val
		"sensitivity": AudioManager.sensitivity = val
	AudioManager.apply_volumes()
	AudioManager.save_settings()

# ------------------------------ rewind screen -----------------------------

func _build_rewind() -> void:
	rewind_panel = Control.new()
	rewind_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	rewind_panel.visible = false
	root.add_child(rewind_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.02, 0.03, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	rewind_panel.add_child(bg)
	var stripes := ColorRect.new()
	stripes.color = Color(0.72, 0.24, 0.18, 0.1)
	stripes.set_anchors_preset(Control.PRESET_CENTER)
	stripes.offset_left = -520
	stripes.offset_right = 520
	stripes.offset_top = -4
	stripes.offset_bottom = 4
	rewind_panel.add_child(stripes)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.offset_left = -430
	v.offset_right = 430
	v.offset_top = -220
	v.offset_bottom = 220
	v.add_theme_constant_override("separation", 16)
	rewind_panel.add_child(v)
	var kicker := UIKit.label("DEATH · TIMELINE COLLAPSE", 20, UIKit.DANGER, "heading")
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kicker)
	rewind_text = UIKit.wrapped("", 22, UIKit.CREAM, "body")
	rewind_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(rewind_text)
	rewind_loop = UIKit.label("", 26, UIKit.AMBER_BRIGHT, "display")
	rewind_loop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(rewind_loop)
	var skip := UIKit.button("REWIND NOW", true, 48)
	skip.custom_minimum_size = Vector2(240, 48)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.pressed.connect(func(): game.skip_rewind())
	v.add_child(skip)

func show_rewind(text: String, loop_num: int) -> void:
	rewind_panel.visible = true
	rewind_text.text = text
	rewind_loop.text = "LOOP %d" % loop_num
	rewind_panel.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(rewind_panel, "modulate", Color(1, 1, 1, 1), 0.6)

func hide_rewind() -> void:
	rewind_panel.visible = false

# ------------------------------ ending screen -----------------------------

func _build_ending() -> void:
	ending_panel = Control.new()
	ending_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ending_panel.visible = false
	root.add_child(ending_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.055, 0.07, 0.985)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ending_panel.add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 120
	scroll.offset_right = -120
	scroll.offset_top = 48
	scroll.offset_bottom = -48
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ending_panel.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 14)
	scroll.add_child(v)
	ending_kicker = UIKit.label("", 18, UIKit.AMBER, "heading")
	ending_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ending_kicker)
	ending_title = UIKit.label("", 58, UIKit.CREAM, "display")
	ending_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ending_title)
	v.add_child(UIKit.divider(UIKit.AMBER))
	ending_paragraphs = VBoxContainer.new()
	ending_paragraphs.add_theme_constant_override("separation", 12)
	v.add_child(ending_paragraphs)
	ending_stats = UIKit.label("", 16, UIKit.AMBER_BRIGHT, "heading")
	ending_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ending_stats)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var again := UIKit.button("NEW GAME", true, 50)
	again.custom_minimum_size = Vector2(220, 50)
	again.pressed.connect(func(): game.restart_new_game())
	row.add_child(again)
	var menu := UIKit.button("RETURN TO MENU", false, 50)
	menu.custom_minimum_size = Vector2(220, 50)
	menu.pressed.connect(func(): game.quit_to_menu())
	row.add_child(menu)

func show_ending(kicker: String, title: String, paragraphs: Array, stats: String) -> void:
	ending_panel.visible = true
	ending_kicker.text = kicker
	ending_title.text = title
	ending_stats.text = stats
	for c in ending_paragraphs.get_children():
		c.queue_free()
	for p in paragraphs:
		var l := UIKit.wrapped(str(p), 19, UIKit.TEXT, "body")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ending_paragraphs.add_child(l)

func hide_ending() -> void:
	ending_panel.visible = false

# ---------------------------------- fade ----------------------------------

func _build_fade() -> void:
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.02, 0.025, 0.03, 1.0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.modulate.a = 0.0
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)
	# Fade sits above everything except nothing.
	root.move_child(fade_rect, root.get_child_count() - 1)

func fade_to(alpha: float, duration: float = 0.25) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "modulate:a", alpha, duration)
	await tw.finished

func set_hud_visible(on: bool) -> void:
	if hud != null:
		hud.visible = on

func any_modal_open() -> bool:
	return notebook_ui.visible or board_ui.visible or map_ui.visible or pause_panel.visible or inspect_layer.visible or dialogue_layer.visible
