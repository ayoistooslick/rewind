extends PanelContainer

## District map with roads, landmarks, places and the detective's position.

const UIKit = preload("res://scripts/ui/ui_kit.gd")

var game: Node = null
var canvas: Control

func setup(game_node: Node) -> void:
	game = game_node
	visible = false
	theme = UIKit.make_theme()
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -490
	offset_right = 490
	offset_top = -310
	offset_bottom = 310
	custom_minimum_size = Vector2(980, 620)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	head.add_child(UIKit.label("VEYRA · DISTRICT MAP", 30, UIKit.CREAM, "display"))
	var sub := UIKit.label("COASTAL CITY · POP. 214,000", 15, UIKit.AMBER, "heading")
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	var close := UIKit.button("CLOSE  ✕", false, 40)
	close.custom_minimum_size = Vector2(110, 40)
	close.pressed.connect(func(): close_map())
	head.add_child(close)
	root.add_child(UIKit.divider())
	canvas = Control.new()
	canvas.custom_minimum_size = Vector2(940, 500)
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.draw.connect(_draw_map)
	root.add_child(canvas)

const WORLD_MIN := Vector2(-180, -200)
const WORLD_MAX := Vector2(180, 200)

func _to_map(p: Vector2, rect: Rect2) -> Vector2:
	var u := (p.x - WORLD_MIN.x) / (WORLD_MAX.x - WORLD_MIN.x)
	var v := (p.y - WORLD_MIN.y) / (WORLD_MAX.y - WORLD_MIN.y)
	return rect.position + Vector2(u * rect.size.x, v * rect.size.y)

func _draw_map() -> void:
	var rect := Rect2(Vector2(10, 6), canvas.size - Vector2(20, 12))
	# Keep the map proportional to world coordinates.
	var w := rect.size.x
	var h := rect.size.y
	if w / h > 360.0 / 400.0:
		w = h * 360.0 / 400.0
	else:
		h = w * 400.0 / 360.0
	var mr := Rect2(rect.position + (rect.size - Vector2(w, h)) * 0.5, Vector2(w, h))
	canvas.draw_rect(mr, Color("0b1115"))
	canvas.draw_rect(mr, UIKit.BORDER, false, 2.0)
	# Sea strip.
	var sea_a := _to_map(Vector2(178, -200), mr)
	canvas.draw_rect(Rect2(sea_a, Vector2(mr.end.x - sea_a.x, mr.size.y)), Color("122b36"))
	# Districts.
	for d in GameState.districts:
		var b = d.get("bounds", [])
		if b.size() != 4:
			continue
		var p0 := _to_map(Vector2(float(b[0]), float(b[2])), mr)
		var p1 := _to_map(Vector2(float(b[1]), float(b[3])), mr)
		var col := Color(str(d.get("color", "#d6a041")))
		var is_here := str(d.get("id", "")) == GameState.current_district
		canvas.draw_rect(Rect2(p0, p1 - p0), Color(col.r, col.g, col.b, 0.14 if is_here else 0.06))
		canvas.draw_rect(Rect2(p0, p1 - p0), Color(col.r, col.g, col.b, 0.55), false, 1.5)
		var name_pos := p0 + Vector2(6, 16)
		canvas.draw_string(UIKit.font("heading"), name_pos, str(d.get("short", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col.r, col.g, col.b, 0.9))
	# Roads from the world builder.
	var segs: Array = []
	var world = game.get("world") if game != null else null
	if world != null:
		segs = world.get("road_segments_cache")
		if segs == null:
			segs = []
	for r in segs:
		var a := _to_map(Vector2(float(r[0]), float(r[1])), mr)
		var b := _to_map(Vector2(float(r[2]), float(r[3])), mr)
		canvas.draw_line(a, b, Color("39434a"), max(2.0, float(r[4]) * mr.size.x / 360.0))
	# Places.
	for p in GameState.places:
		var door: Dictionary = p.get("door", {})
		var m := _to_map(Vector2(float(door.get("x", 0)), float(door.get("z", 0))), mr)
		canvas.draw_circle(m, 5.0, UIKit.AMBER)
		canvas.draw_circle(m, 2.0, Color("1b1408"))
		canvas.draw_string(UIKit.font("body"), m + Vector2(8, 4), str(p.get("name", "")).substr(0, 24), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UIKit.CREAM)
	# Player marker.
	var pp := Vector2(GameState.player_position.x, GameState.player_position.z)
	if GameState.current_zone != "city":
		var pl: Dictionary = GameState.place_for_zone(GameState.current_zone)
		var door: Dictionary = pl.get("door", {})
		pp = Vector2(float(door.get("x", 0)), float(door.get("z", 0)))
	var pm := _to_map(pp, mr)
	canvas.draw_circle(pm, 8.0, Color(UIKit.AMBER_BRIGHT.r, UIKit.AMBER_BRIGHT.g, UIKit.AMBER_BRIGHT.b, 0.3))
	canvas.draw_circle(pm, 4.0, UIKit.CREAM)
	# Legend / status.
	var loc_name := "CITY STREETS"
	if GameState.current_zone != "city":
		loc_name = str(GameState.place_for_zone(GameState.current_zone).get("name", GameState.current_zone)).to_upper()
	else:
		loc_name = str(GameState.district_def(GameState.current_district).get("name", "Central District")).to_upper()
	canvas.draw_string(UIKit.font("heading"), mr.position + Vector2(10, mr.size.y - 12), "YOU ARE HERE · " + loc_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIKit.AMBER_BRIGHT)

func open_map() -> void:
	visible = true
	canvas.queue_redraw()

func close_map() -> void:
	visible = false
	if game and game.has_method("on_modal_closed"):
		game.on_modal_closed()
