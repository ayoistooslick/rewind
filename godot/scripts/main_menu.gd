extends Node3D

## Title screen: a rain-soaked Veyra skyline diorama behind the main menu.

const WK = preload("res://scripts/systems/world_kit.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")

var ui_root: Control
var continue_btn: Button
var new_game_btn: Button
var status_label: Label
var settings_panel: PanelContainer
var credits_panel: PanelContainer
var loading := false
var cam: Camera3D
var rain: CPUParticles3D
var t := 0.0

func _ready() -> void:
	AudioManager.play_music("menu")
	AudioManager.play_ambient("rain")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_backdrop()
	_build_ui()

func _build_backdrop() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.09, 0.12, 0.19)
	sm.sky_horizon_color = Color(0.48, 0.32, 0.24)
	sm.ground_bottom_color = Color(0.05, 0.06, 0.08)
	sm.ground_horizon_color = Color(0.3, 0.22, 0.18)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.36, 0.28, 0.24)
	env.fog_density = 0.012
	env_node.environment = env
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-14, 24, 0)
	sun.light_color = Color(1.0, 0.62, 0.38)
	sun.light_energy = 0.55
	add_child(sun)
	cam = Camera3D.new()
	cam.position = Vector3(0, 3.4, 8.5)
	cam.fov = 58.0
	cam.current = true
	add_child(cam)
	cam.look_at(Vector3(0, 4.6, -30))
	var solid := WK.Batch.new()
	var glass := WK.Batch.new()
	var lamps := WK.Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# Street plane.
	solid.box(Vector3(0, -0.4, -30), Vector3(200, 0.8, 90), Color(0.12, 0.13, 0.15))
	# Skyline rows.
	for row in range(3):
		var z := -14.0 - row * 13.0
		var x := -52.0
		while x < 52.0:
			var w := rng.randf_range(5.0, 9.0)
			var h := rng.randf_range(7.0, 24.0) * (1.0 - row * 0.12)
			var col := Color(0.2, 0.2, 0.21).lerp(Color(0.26, 0.24, 0.22), rng.randf())
			if row == 0 and abs(x + w * 0.5) < 9.0:
				h = min(h, 9.0)
			solid.box(Vector3(x + w * 0.5, h * 0.5, z), Vector3(w, h, 6), col)
			solid.box(Vector3(x + w * 0.5, h + 0.4, z), Vector3(w + 0.4, 0.8, 6.4), col.darkened(0.25))
			var cols := int(w / 1.8)
			var floors := int(h / 2.6)
			for f in range(1, floors):
				for c in range(cols):
					if rng.randf() < 0.45:
						var wx := x + 1.0 + c * (w - 1.6) / float(max(1, cols - 1))
						var wy := 1.8 + f * 2.6
						var warm := rng.randf() < 0.8
						lamps.box(Vector3(wx, wy, z + 3.05), Vector3(0.8, 1.0, 0.08), Color(1.0, 0.78, 0.45) if warm else Color(0.72, 0.84, 1.0))
			x += w + rng.randf_range(0.4, 1.8)
	# Street lamps on the promenade.
	for i in range(6):
		var lx := -15.0 + i * 6.0
		solid.cylinder(Vector3(lx, 2.4, -4.0), 0.08, 0.06, 4.8, Color(0.14, 0.15, 0.17), 8)
		lamps.box(Vector3(lx, 4.85, -4.0), Vector3(0.4, 0.16, 0.24), Color(1, 1, 1))
		var l := OmniLight3D.new()
		l.position = Vector3(lx, 4.5, -4.0)
		l.light_color = Color(1.0, 0.74, 0.45)
		l.light_energy = 1.4
		l.omni_range = 11.0
		add_child(l)
	solid.commit(self, WK.opaque_material(), "MenuCity")
	glass.commit(self, WK.glass_material(), "MenuGlass")
	lamps.commit(self, WK.lamp_material(), "MenuLamps")
	# Rain.
	rain = CPUParticles3D.new()
	rain.amount = 420
	rain.lifetime = 1.1
	rain.preprocess = 0.6
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(16, 1, 3)
	rain.direction = Vector3(0.1, -1, 0)
	rain.gravity = Vector3(0, -16, 0)
	rain.initial_velocity_min = 14.0
	rain.initial_velocity_max = 20.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.55)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rm.albedo_color = Color(0.8, 0.84, 0.9, 0.35)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = rm
	rain.mesh = quad
	rain.position = Vector3(0, 8, 2)
	add_child(rain)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.theme = UIKit.make_theme()
	layer.add_child(ui_root)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.06, 0.42)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	v.offset_left = 96
	v.offset_right = 560
	v.offset_top = -300
	v.offset_bottom = 300
	v.add_theme_constant_override("separation", 10)
	ui_root.add_child(v)
	var kicker := UIKit.label("VEYRA METROPOLITAN POLICE  ·  CASE 24-117", 18, UIKit.AMBER, "heading")
	v.add_child(kicker)
	var title := UIKit.label("REWIND", 118, UIKit.CREAM, "display")
	title.add_theme_constant_override("line_spacing", -18)
	v.add_child(title)
	var tag := UIKit.label("rewind till you lose your mind.", 26, UIKit.AMBER_BRIGHT, "type")
	v.add_child(tag)
	v.add_child(UIKit.wrapped("You have twenty-four hours to find her. If you fail, the night starts again.", 17, UIKit.TEXT, "body"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	v.add_child(gap)
	new_game_btn = UIKit.button("NEW GAME", true, 54)
	new_game_btn.custom_minimum_size = Vector2(360, 54)
	new_game_btn.pressed.connect(_on_new_game)
	v.add_child(new_game_btn)
	continue_btn = UIKit.button("CONTINUE", false, 50)
	continue_btn.custom_minimum_size = Vector2(360, 50)
	continue_btn.pressed.connect(_on_continue)
	v.add_child(continue_btn)
	var settings_btn := UIKit.button("SETTINGS", false, 50)
	settings_btn.custom_minimum_size = Vector2(360, 50)
	settings_btn.pressed.connect(func(): settings_panel.visible = true)
	v.add_child(settings_btn)
	var credits_btn := UIKit.button("CREDITS", false, 50)
	credits_btn.custom_minimum_size = Vector2(360, 50)
	credits_btn.pressed.connect(func(): credits_panel.visible = true)
	v.add_child(credits_btn)
	var quit_btn := UIKit.button("QUIT", false, 50)
	quit_btn.custom_minimum_size = Vector2(360, 50)
	quit_btn.pressed.connect(func(): get_tree().quit())
	v.add_child(quit_btn)
	status_label = UIKit.label("", 15, UIKit.MUTED, "body")
	v.add_child(status_label)
	var footer := UIKit.label("An original detective thriller in one night  ·  Offline  ·  Godot 4.8", 13, UIKit.MUTED, "body")
	footer.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	footer.offset_left = 96
	footer.offset_top = -40
	footer.offset_right = 700
	footer.offset_bottom = -16
	ui_root.add_child(footer)
	_refresh_save_state()
	_build_settings_panel(layer)
	_build_credits_panel(layer)
	if new_game_btn != null:
		new_game_btn.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if settings_panel != null and settings_panel.visible:
			settings_panel.visible = false
			new_game_btn.grab_focus()
			get_viewport().set_input_as_handled()
		elif credits_panel != null and credits_panel.visible:
			credits_panel.visible = false
			new_game_btn.grab_focus()
			get_viewport().set_input_as_handled()

func _refresh_save_state() -> void:
	var has := SaveManager.has_save()
	continue_btn.disabled = not has
	status_label.text = "Saved shift found — continue where you left off." if has else "No saved shift yet. Start a new game to begin."

func _build_settings_panel(layer: CanvasLayer) -> void:
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -310
	settings_panel.offset_right = 310
	settings_panel.offset_top = -250
	settings_panel.offset_bottom = 250
	settings_panel.visible = false
	layer.add_child(settings_panel)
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
		s.value_changed.connect(func(v2): _set_setting(key, v2))
		row.add_child(s)
		v.add_child(row)
	var touch := CheckBox.new()
	touch.text = "Show touch controls in game"
	touch.button_pressed = AudioManager.show_touch
	touch.toggled.connect(func(on):
		AudioManager.show_touch = on
		AudioManager.save_settings())
	v.add_child(touch)
	var inv := CheckBox.new()
	inv.text = "Invert camera Y"
	inv.button_pressed = AudioManager.invert_y
	inv.toggled.connect(func(on):
		AudioManager.invert_y = on
		AudioManager.save_settings())
	v.add_child(inv)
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

func _build_credits_panel(layer: CanvasLayer) -> void:
	credits_panel = PanelContainer.new()
	credits_panel.set_anchors_preset(Control.PRESET_CENTER)
	credits_panel.offset_left = -380
	credits_panel.offset_right = 380
	credits_panel.offset_top = -270
	credits_panel.offset_bottom = 270
	credits_panel.visible = false
	layer.add_child(credits_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	credits_panel.add_child(v)
	v.add_child(UIKit.label("CREDITS", 30, UIKit.CREAM, "display"))
	v.add_child(UIKit.divider())
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	sc.add_child(body)
	var lines := [
		"REWIND — an original detective thriller in one night.",
		"Created for this project in Godot 4.8 with GDScript.",
		"Character models: Quaternius 'Animated Men' and 'Animated Women' packs (CC0). Rigged skeletal animation, palettes and look-at by the REWIND character controller.",
		"City of Veyra, interiors, vehicles and props: built procedurally in code from the shared geometry kit.",
		"Music, ambience and sound effects: synthesised at runtime by the REWIND audio engine.",
		"Typefaces: Barlow Condensed, Inter, Caveat and Special Elite (SIL Open Font License).",
		"Engine: Godot Engine 4.8 (MIT).",
		"All characters, places and events are fictional.",
	]
	for line in lines:
		body.add_child(UIKit.wrapped(line, 15, UIKit.TEXT, "body"))
	var close := UIKit.button("CLOSE", true, 46)
	close.pressed.connect(func(): credits_panel.visible = false)
	v.add_child(close)

func _on_new_game() -> void:
	if loading:
		return
	loading = true
	AudioManager.play_ui()
	GameState.reset_for_new_game(false)
	SceneManager.change_scene("res://scenes/game.tscn")

func _on_continue() -> void:
	if loading:
		return
	AudioManager.play_ui()
	if not SaveManager.load():
		status_label.text = "The saved shift could not be read."
		return
	loading = true
	SceneManager.change_scene("res://scenes/game.tscn")

func _process(delta: float) -> void:
	t += delta
	if cam != null:
		cam.position.x = sin(t * 0.12) * 2.2
		cam.position.y = 3.4 + sin(t * 0.2) * 0.25
		cam.look_at(Vector3(0, 4.4, -30))
