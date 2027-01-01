extends RefCounted

## Constructs the eight enterable interiors of Veyra with furniture, lighting,
## examine points and exit doorways. Each room sits at its own far-off origin so
## it never overlaps the city geometry.

const WK = preload("res://scripts/systems/world_kit.gd")

var mats: Dictionary
var interiors_root: Node3D

func build(root: Node3D, p_mats: Dictionary, origins: Dictionary) -> Dictionary:
	mats = p_mats
	interiors_root = Node3D.new()
	interiors_root.name = "Interiors"
	root.add_child(interiors_root)
	var out := {"roots": {}, "spawns": {}, "inspects": [], "boards": [], "exits": [], "lights": [], "colliders": {}}
	_build_hq(origins, out)
	_build_cafe(origins, out)
	_build_kayo_apt(origins, out)
	_build_sachiko(origins, out)
	_build_annex(origins, out)
	_build_medical(origins, out)
	_build_transit(origins, out)
	_build_pump(origins, out)
	return out

# ------------------------------- room shell -------------------------------

func _new_room(id: String, origins: Dictionary, w: float, d: float, h: float, floor_col: Color, wall_col: Color, trim_col: Color) -> Dictionary:
	var o: Dictionary = origins.get(id, {"x": 420.0 + 36.0 * 0, "z": 0.0})
	var ox := float(o.get("x", 420.0))
	var oz := float(o.get("z", 0.0))
	var root := Node3D.new()
	root.name = "Interior_" + id
	root.position = Vector3(ox, 0, oz)
	interiors_root.add_child(root)
	var rm := {
		"id": id, "root": root, "origin": Vector3(ox, 0, oz), "w": w, "d": d, "h": h,
		"b": WK.Batch.new(), "g": WK.Batch.new(), "lamps": WK.Batch.new(), "cols": [], "lights": [],
	}
	# Floor with a border inlay.
	rm.b.box(Vector3(0, -0.1, 0), Vector3(w, 0.2, d), floor_col)
	rm.b.box(Vector3(0, 0.005, 0), Vector3(w - 1.2, 0.02, d - 1.2), floor_col.lightened(0.07))
	# Walls (thickness 0.3).
	rm.b.box(Vector3(0, h * 0.5, -d * 0.5), Vector3(w + 0.6, h, 0.3), wall_col)
	rm.b.box(Vector3(0, h * 0.5, d * 0.5), Vector3(w + 0.6, h, 0.3), wall_col)
	rm.b.box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(0.3, h, d), wall_col)
	rm.b.box(Vector3(w * 0.5, h * 0.5, 0), Vector3(0.3, h, d), wall_col)
	# Dado / trim along the walls.
	rm.b.box(Vector3(0, 0.18, -d * 0.5 + 0.22), Vector3(w, 0.36, 0.1), trim_col)
	rm.b.box(Vector3(0, 0.18, d * 0.5 - 0.22), Vector3(w, 0.36, 0.1), trim_col)
	rm.b.box(Vector3(-w * 0.5 + 0.22, 0.18, 0), Vector3(0.1, 0.36, d), trim_col)
	rm.b.box(Vector3(w * 0.5 - 0.22, 0.18, 0), Vector3(0.1, 0.36, d), trim_col)
	# Wall top molding.
	rm.b.box(Vector3(0, h - 0.16, -d * 0.5 + 0.2), Vector3(w, 0.2, 0.12), trim_col)
	rm.b.box(Vector3(0, h - 0.16, d * 0.5 - 0.2), Vector3(w, 0.2, 0.12), trim_col)
	# Ceiling.
	rm.b.box(Vector3(0, h + 0.06, 0), Vector3(w + 0.6, 0.14, d + 0.6), wall_col.darkened(0.25))
	# Collision perimeter + floor.
	rm.cols.append([Vector3(0, -0.15, 0), Vector3(w + 2.0, 0.3, d + 2.0)])
	rm.cols.append([Vector3(0, h * 0.5, -d * 0.5 - 0.15), Vector3(w + 1.0, h, 0.3)])
	rm.cols.append([Vector3(0, h * 0.5, d * 0.5 + 0.15), Vector3(w + 1.0, h, 0.3)])
	rm.cols.append([Vector3(-w * 0.5 - 0.15, h * 0.5, 0), Vector3(0.3, h, d + 1.0)])
	rm.cols.append([Vector3(w * 0.5 + 0.15, h * 0.5, 0), Vector3(0.3, h, d + 1.0)])
	return rm

func _finish_room(rm: Dictionary, out: Dictionary) -> void:
	var root: Node3D = rm.root
	rm.b.commit(root, mats["opaque"], "Shell")
	rm.g.commit(root, mats["glass"], "Glazing")
	rm.lamps.commit(root, mats["lamp"], "LampPanels")
	WK.add_collider_boxes(root, rm.cols)
	out.roots[rm.id] = root
	out.colliders[rm.id] = rm.cols
	var o: Vector3 = rm.origin
	for l in rm.lights:
		out.lights.append(l)
	# Default exit at the front of the room, near the entrance.
	var ez: float = float(rm.d) * 0.5 - 0.6
	var ex := 0.0
	out.exits.append({"zone": rm.id, "pos": o + Vector3(ex, 0, ez), "radius": 2.6, "label": "Leave " + str(rm.id).replace("_", " ").capitalize()})
	out.spawns[rm.id] = {"pos": o + Vector3(0, 0.05, ez - 1.2), "facing": 0.0}

func _ceiling_lamp(rm: Dictionary, x: float, z: float, color: Color = Color(1.0, 0.86, 0.66), energy: float = 1.1, rng: float = 9.0) -> void:
	var h: float = float(rm.h)
	rm.lamps.box(Vector3(x, h - 0.1, z), Vector3(1.2, 0.08, 0.32), Color(1, 1, 1))
	var l := OmniLight3D.new()
	l.position = Vector3(x, h - 0.5, z)
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	rm.root.add_child(l)
	rm.lights.append(l)

func _inspect(rm: Dictionary, id: String, title: String, subtitle: String, lx: float, ly: float, lz: float, radius: float, ev_id: String, mem_id: String, kind: String, desc: String, text: String) -> void:
	var o: Vector3 = rm.origin
	var entry := {
		"id": id, "zone": rm.id, "pos": o + Vector3(lx, ly, lz), "radius": radius,
		"title": title, "subtitle": subtitle, "evidence_id": ev_id, "memory_id": mem_id,
		"primary_kind": kind, "description": desc, "collect_text": text,
	}
	# Stored on the world builder through a shared array reference.
	rm["out_inspects"].append(entry)

func _table(b: WK.Batch, x: float, y: float, z: float, w: float, d: float, col: Color, leg_col: Color) -> void:
	b.box(Vector3(x, y, z), Vector3(w, 0.08, d), col)
	b.box(Vector3(x - w * 0.5 + 0.12, y - 0.38, z - d * 0.5 + 0.12), Vector3(0.1, 0.76, 0.1), leg_col)
	b.box(Vector3(x + w * 0.5 - 0.12, y - 0.38, z - d * 0.5 + 0.12), Vector3(0.1, 0.76, 0.1), leg_col)
	b.box(Vector3(x - w * 0.5 + 0.12, y - 0.38, z + d * 0.5 - 0.12), Vector3(0.1, 0.76, 0.1), leg_col)
	b.box(Vector3(x + w * 0.5 - 0.12, y - 0.38, z + d * 0.5 - 0.12), Vector3(0.1, 0.76, 0.1), leg_col)

func _chair(b: WK.Batch, x: float, z: float, col: Color, rot: float = 0.0) -> void:
	b.box(Vector3(x, 0.46, z), Vector3(0.48, 0.08, 0.46), col, rot)
	b.box(Vector3(x, 0.78, z - 0.21), Vector3(0.46, 0.5, 0.07), col, rot)
	b.box(Vector3(x, 0.22, z), Vector3(0.12, 0.44, 0.12), Color(0.2, 0.2, 0.21), rot)

func _shelf(b: WK.Batch, x: float, z: float, w: float, h: float, depth: float, col: Color, rot_y: float = 0.0, fill: Color = Color(0.5, 0.42, 0.3)) -> void:
	b.box(Vector3(x, h * 0.5, z), Vector3(w, h, depth), col.darkened(0.25), rot_y)
	var levels := int(h / 0.55)
	for i in range(levels):
		var ly := 0.35 + i * 0.55
		b.box(Vector3(x, ly, z + depth * 0.5), Vector3(w - 0.1, 0.42, 0.08), fill.lightened(0.05 * (i % 3)), rot_y)
	b.box(Vector3(x, h + 0.02, z), Vector3(w + 0.1, 0.08, depth + 0.08), col.darkened(0.1), rot_y)

func _window_pane(rm: Dictionary, x: float, y: float, z: float, w: float, h: float, rot_y: float = 0.0) -> void:
	# Dark blue backing + glass sheet + frame.
	rm.b.box(Vector3(x, y, z), Vector3(w + 0.24, h + 0.24, 0.1), Color(0.2, 0.19, 0.17), rot_y)
	rm.g.box(Vector3(x, y, z + 0.02), Vector3(w, h, 0.14), Color(1, 1, 1), rot_y)
	rm.b.box(Vector3(x, y, z + 0.08), Vector3(0.08, h, 0.08), Color(0.16, 0.15, 0.14), rot_y)
	rm.b.box(Vector3(x, y, z + 0.08), Vector3(w, 0.08, 0.08), Color(0.16, 0.15, 0.14), rot_y)

# --------------------------------- rooms ---------------------------------

func _build_hq(origins: Dictionary, out: Dictionary) -> void:
	var rm := _new_room("hq", origins, 26.0, 18.0, 4.2, Color(0.36, 0.38, 0.4), Color(0.56, 0.53, 0.46), Color(0.22, 0.24, 0.26))
	rm["out_inspects"] = out.inspects
	var b: WK.Batch = rm.b
	var g: WK.Batch = rm.g
	var wood := Color(0.42, 0.32, 0.24)
	var dark_wood := Color(0.3, 0.23, 0.18)
	var steel := Color(0.44, 0.47, 0.49)
	var paper := Color(0.82, 0.78, 0.68)
	_window_pane(rm, -8.0, 2.5, -8.88, 4.4, 1.9)
	_window_pane(rm, 8.0, 2.5, -8.88, 4.4, 1.9)
	b.box(Vector3(0, 0.02, -3.0), Vector3(13.0, 0.04, 6.0), Color(0.22, 0.26, 0.3))
	for lx in [-9.0, -3.0, 3.0, 9.0]:
		for lz in [-4.5, 0.5, 5.0]:
			_ceiling_lamp(rm, lx, lz, Color(1.0, 0.88, 0.7), 0.85, 9.5)
	# Reception.
	_table(b, -8.8, 0.86, -0.9, 3.1, 1.05, wood, dark_wood)
	b.box(Vector3(-8.8, 0.5, -0.36), Vector3(3.1, 0.86, 0.08), Color(0.24, 0.33, 0.4))
	b.box(Vector3(-9.5, 1.2, -1.05), Vector3(0.62, 0.4, 0.06), Color(0.12, 0.15, 0.17))
	g.box(Vector3(-9.5, 1.2, -1.0), Vector3(0.54, 0.32, 0.04), Color(1, 1, 1))
	_chair(b, -8.2, 0.4, Color(0.15, 0.17, 0.19))
	# Bullpen desks.
	for i in range(3):
		var dx := -5.4 + i * 2.5
		_table(b, dx, 0.8, -4.4, 1.9, 0.95, wood, dark_wood)
		b.box(Vector3(dx - 0.4, 1.02, -4.6), Vector3(0.56, 0.36, 0.06), Color(0.12, 0.15, 0.17))
		g.box(Vector3(dx - 0.4, 1.02, -4.55), Vector3(0.48, 0.28, 0.04), Color(1, 1, 1))
		b.box(Vector3(dx + 0.5, 0.87, -4.35), Vector3(0.4, 0.1, 0.5), paper, 0.08)
		_chair(b, dx, -3.35, Color(0.15, 0.17, 0.19))
	# Kayo's case table.
	_table(b, -1.2, 0.92, -2.95, 2.2, 1.0, wood, dark_wood)
	b.box(Vector3(-1.2, 0.97, -2.95), Vector3(0.64, 0.05, 0.86), Color(0.55, 0.24, 0.2), 0.05)
	b.box(Vector3(-1.17, 1.01, -2.94), Vector3(0.58, 0.05, 0.8), Color(0.78, 0.68, 0.46), -0.04)
	b.box(Vector3(-0.5, 0.97, -2.9), Vector3(0.3, 0.03, 0.4), Color(0.25, 0.34, 0.41), 0.2)
	rm.cols.append([Vector3(-1.2, 0.5, -2.95), Vector3(2.2, 1.0, 1.0)])
	# Gaku's desk.
	_table(b, 4.2, 0.8, -3.35, 2.4, 0.95, wood, dark_wood)
	b.box(Vector3(3.55, 1.05, -3.55), Vector3(0.64, 0.4, 0.06), Color(0.12, 0.15, 0.17))
	g.box(Vector3(3.55, 1.05, -3.5), Vector3(0.56, 0.32, 0.04), Color(1, 1, 1))
	b.box(Vector3(4.9, 0.86, -3.4), Vector3(0.36, 0.12, 0.5), Color(0.76, 0.64, 0.4), 0.1)
	_chair(b, 4.3, -2.35, Color(0.15, 0.17, 0.19))
	# Wall calendar + evidence board on the back wall.
	b.box(Vector3(-1.9, 2.25, -8.86), Vector3(0.56, 0.76, 0.06), paper)
	b.box(Vector3(-1.9, 2.5, -8.82), Vector3(0.5, 0.2, 0.04), Color(0.72, 0.24, 0.2))
	b.box(Vector3(-6.0, 1.95, -8.84), Vector3(4.2, 2.1, 0.1), Color(0.5, 0.36, 0.24))
	b.box(Vector3(-6.0, 1.95, -8.86), Vector3(4.5, 2.4, 0.06), Color(0.24, 0.18, 0.13))
	for i in range(10):
		b.box(Vector3(-7.7 + (i % 5) * 0.86, 2.4 - (i / 5) * 0.85, -8.77), Vector3(0.42, 0.5, 0.03), [paper, Color(0.8, 0.72, 0.56), Color(0.62, 0.72, 0.8)][i % 3], (i % 3 - 1) * 0.08)
		out.boards.append({"zone": "hq", "pos": (rm.origin as Vector3) + Vector3(-6.0, 1.5, -8.2), "radius": 2.8})
	# Filing cabinets, plant, water cooler, noticeboard.
	for i in range(4):
		b.box(Vector3(-12.0, 0.75, -6.5 + i * 1.3), Vector3(0.9, 1.5, 1.1), steel, 0.0)
		for j in range(3):
			b.box(Vector3(-11.53, 0.4 + j * 0.45, -6.5 + i * 1.3), Vector3(0.05, 0.3, 0.9), steel.darkened(0.15))
	b.box(Vector3(11.8, 0.35, 6.4), Vector3(0.7, 0.7, 0.7), Color(0.72, 0.7, 0.64))
	b.cylinder(Vector3(11.8, 0.95, 6.4), 0.26, 0.3, 0.5, Color(0.56, 0.68, 0.76), 10)
	b.cylinder(Vector3(-12.0, 0.35, 7.0), 0.35, 0.3, 0.7, Color(0.5, 0.34, 0.24), 10)
	b.sphere_approx(Vector3(-12.0, 1.2, 7.0), 0.6, Color(0.24, 0.38, 0.24), 4, 7)
	_inspect(rm, "hq_case_file", "Kayo's case file", "Case 24-117 · victim's binder", -1.2, 1.0, -2.45, 2.4, "kayo_case_file", "", "photograph",
		"A folder lying open on the case table. The cover reads CASE 24-117 · HINAZUKI, K.",
		"Kayo Hinazuki, 28, records analyst. Last seen leaving the Municipal Records Annex at approximately 21:15. No body, no ransom note, no activity on her bank cards.")
	_inspect(rm, "hq_calendar", "Old wall calendar", "Investigation room · back wall", -1.9, 2.25, -8.0, 2.0, "", "m_hq_calendar", "examine",
		"A paper calendar pinned beside the board. The month is wrong by two weeks.",
		"The calendar still says March. The 14th has been crossed out and rewritten twice. Nobody has changed the page since Kayo went missing. On the back of the pad, someone has written a date: '08:00 — case review'.")
	_finish_room(rm, out)
	out.exits[out.exits.size() - 1]["label"] = "Leave Police HQ"

func _build_cafe(origins: Dictionary, out: Dictionary) -> void:
	var rm := _new_room("cafe", origins, 14.0, 10.0, 3.6, Color(0.42, 0.33, 0.25), Color(0.5, 0.38, 0.3), Color(0.24, 0.2, 0.16))
	rm["out_inspects"] = out.inspects
	var b: WK.Batch = rm.b
	var g: WK.Batch = rm.g
	var counter := Color(0.36, 0.24, 0.17)
	var top := Color(0.66, 0.58, 0.46)
	_window_pane(rm, -3.6, 1.7, 4.88, 4.6, 1.9)
	_window_pane(rm, 3.6, 1.7, 4.88, 4.6, 1.9)
	for lx in [-3.6, 3.6]:
		for lz in [-2.4, 1.6]:
			_ceiling_lamp(rm, lx, lz, Color(1.0, 0.8, 0.56), 0.9, 8.0)
	# Counter along the back wall.
	b.box(Vector3(0, 0.55, -4.0), Vector3(9.4, 1.1, 1.1), counter)
	b.box(Vector3(0, 1.13, -4.0), Vector3(9.8, 0.08, 1.3), top)
	rm.cols.append([Vector3(0, 0.6, -4.0), Vector3(9.4, 1.2, 1.1)])
	# Espresso machine and register.
	b.box(Vector3(-3.4, 1.36, -4.05), Vector3(0.9, 0.5, 0.6), Color(0.62, 0.64, 0.66))
	b.box(Vector3(-3.4, 1.15, -3.75), Vector3(0.3, 0.1, 0.2), Color(0.2, 0.2, 0.2))
	b.box(Vector3(-2.2, 1.32, -3.9), Vector3(0.5, 0.3, 0.4), Color(0.2, 0.22, 0.24))
	g.box(Vector3(-2.2, 1.42, -3.68), Vector3(0.36, 0.14, 0.04), Color(1, 1, 1))
	# Pastry case (glass).
	b.box(Vector3(-0.6, 1.3, -4.0), Vector3(1.2, 0.05, 0.8), Color(0.3, 0.3, 0.3))
	g.box(Vector3(-0.6, 1.48, -4.0), Vector3(1.15, 0.36, 0.75), Color(1, 1, 1))
	for i in range(4):
		b.box(Vector3(-1.0 + i * 0.26, 1.36, -4.0), Vector3(0.18, 0.1, 0.22), [Color(0.8, 0.6, 0.32), Color(0.7, 0.4, 0.3)][i % 2])
	# Print counter & printer station at +1.8.
	b.box(Vector3(1.8, 1.2, -4.0), Vector3(1.3, 0.5, 0.8), Color(0.32, 0.34, 0.36))
	b.box(Vector3(1.8, 1.48, -4.0), Vector3(1.1, 0.06, 0.7), Color(0.72, 0.72, 0.7))
	b.box(Vector3(2.9, 1.42, -4.05), Vector3(0.4, 0.42, 0.3), Color(0.24, 0.26, 0.28))
	g.box(Vector3(2.9, 1.55, -3.88), Vector3(0.28, 0.06, 0.04), Color(1, 1, 1))
	# Print wall (inspect).
	b.box(Vector3(1.55, 2.15, -4.86), Vector3(4.4, 1.2, 0.06), Color(0.28, 0.22, 0.18))
	for i in range(6):
		b.box(Vector3(-0.4 + i * 0.78, 2.15, -4.8), Vector3(0.4, 0.52, 0.03), [Color(0.2, 0.26, 0.32), Color(0.56, 0.5, 0.42), Color(0.3, 0.36, 0.34)][i % 3], (i - 2) * 0.04)
	# Back shelving with cups and beans.
	_shelf(b, 5.2, -4.6, 2.6, 2.4, 0.5, counter, 0.0, Color(0.56, 0.42, 0.3))
	# Cafe tables.
	for i in range(4):
		var tx := -4.2 + (i % 2) * 5.6
		var tz := 0.6 + (i / 2) * 2.4
		if i >= 2:
			tx += 1.2
		_table(b, tx, 0.74, tz, 1.1, 1.1, top, Color(0.2, 0.2, 0.21))
		_chair(b, tx - 0.85, tz, Color(0.4, 0.28, 0.2))
		_chair(b, tx + 0.85, tz, Color(0.4, 0.28, 0.2))
		b.cylinder(Vector3(tx + 0.2, 0.82, tz + 0.15), 0.06, 0.07, 0.12, Color(0.86, 0.84, 0.78), 8)
	# Pendant lights (emissive only).
	for i in range(3):
		b.cylinder(Vector3(-3.0 + i * 3.0, 2.75, 0.6), 0.02, 0.02, 1.5, Color(0.16, 0.16, 0.16), 6)
		rm.lamps.cylinder(Vector3(-3.0 + i * 3.0, 2.0, 0.6), 0.26, 0.1, 0.3, Color(1, 1, 1), 10)
		_ceiling_lamp(rm, -3.0 + i * 3.0, 0.6, Color(1.0, 0.78, 0.5), 0.55, 6.0)
	b.cylinder(Vector3(-6.2, 0.35, 4.2), 0.3, 0.26, 0.7, Color(0.46, 0.3, 0.22), 9)
	b.sphere_approx(Vector3(-6.2, 1.15, 4.2), 0.55, Color(0.26, 0.4, 0.24), 4, 7)
	_inspect(rm, "cafe_prints", "Airi's print wall", "Behind the print counter", 1.55, 2.15, -4.35, 1.9, "", "m_airi_prints", "examine",
		"A wire of drying test prints behind the print counter. All of them are night shots of the same rain-soaked town.",
		"Nine prints pegged to a wire: empty platforms, wet roads, a cat under a lamp, the harbour at four in the morning. Every photograph is of Veyra at night. Airi sees this city better than the people who own it.")
	_finish_room(rm, out)
	out.exits[out.exits.size() - 1]["label"] = "Leave Halcyon Café & Print"

func _build_kayo_apt(origins: Dictionary, out: Dictionary) -> void:
	var rm := _new_room("kayo_apt", origins, 9.0, 8.0, 3.2, Color(0.45, 0.37, 0.28), Color(0.68, 0.64, 0.55), Color(0.32, 0.27, 0.21))
	rm["out_inspects"] = out.inspects
	var b: WK.Batch = rm.b
	var g: WK.Batch = rm.g
	var wood := Color(0.4, 0.3, 0.22)
	_window_pane(rm, 2.4, 1.75, 3.88, 2.6, 1.6)
	for lx in [-2.4, 2.4]:
		_ceiling_lamp(rm, lx, -1.0, Color(1.0, 0.8, 0.58), 0.75, 7.0)
		_ceiling_lamp(rm, lx, 1.8, Color(1.0, 0.8, 0.58), 0.6, 6.0)
	# Bed along the left wall.
	b.box(Vector3(-3.3, 0.3, 1.2), Vector3(2.0, 0.55, 3.4), Color(0.34, 0.28, 0.24))
	b.box(Vector3(-3.3, 0.62, 1.2), Vector3(1.9, 0.14, 3.3), Color(0.5, 0.46, 0.52))
	b.box(Vector3(-3.3, 0.7, 2.5), Vector3(1.5, 0.14, 0.5), Color(0.8, 0.78, 0.72))
	b.box(Vector3(-3.3, 0.36, -0.65), Vector3(2.0, 0.9, 0.14), wood)
	# Desk with diary (inspect).
	_table(b, -1.8, 0.8, -3.05, 1.9, 0.8, wood, Color(0.26, 0.2, 0.15))
	b.box(Vector3(-1.8, 0.85, -3.05), Vector3(0.44, 0.04, 0.6), Color(0.52, 0.42, 0.32), 0.15)
	b.box(Vector3(-1.8, 0.88, -3.05), Vector3(0.38, 0.02, 0.52), Color(0.88, 0.85, 0.76), 0.15)
	b.box(Vector3(-1.0, 0.88, -3.15), Vector3(0.28, 0.12, 0.36), Color(0.68, 0.78, 0.8), 0.05)
	b.cylinder(Vector3(-2.3, 0.88, -3.15), 0.09, 0.06, 0.2, Color(0.82, 0.76, 0.62), 9)
	_chair(b, -1.8, -2.2, Color(0.28, 0.24, 0.22))
	rm.cols.append([Vector3(-1.8, 0.5, -3.05), Vector3(1.9, 1.0, 0.8)])
	# Desk calendar on wall.
	b.box(Vector3(0.35, 1.95, -3.86), Vector3(0.72, 0.8, 0.05), Color(0.86, 0.82, 0.72))
	b.box(Vector3(0.35, 2.22, -3.83), Vector3(0.72, 0.22, 0.04), Color(0.62, 0.26, 0.22))
	b.box(Vector3(0.6, 1.82, -3.82), Vector3(0.2, 0.2, 0.03), Color(0.86, 0.68, 0.28))
	# Photo wall (inspect) on the right near the sofa.
	b.box(Vector3(1.5, 0.42, 1.4), Vector3(3.0, 0.72, 1.0), Color(0.34, 0.36, 0.4))
	b.box(Vector3(1.5, 0.8, 1.4), Vector3(3.0, 0.18, 1.0), Color(0.42, 0.44, 0.48))
	b.box(Vector3(1.5, 0.5, 2.3), Vector3(3.0, 0.66, 0.16), Color(0.38, 0.4, 0.44))
	b.box(Vector3(4.4, 1.9, 1.0), Vector3(0.1, 1.2, 3.0), Color(0.3, 0.26, 0.2))
	for i in range(4):
		b.box(Vector3(4.33, 1.9 + (i % 2) * 0.3 - 0.15, -0.1 + (i / 2) * 1.2), Vector3(0.04, 0.46, 0.6), [Color(0.2, 0.26, 0.32), Color(0.5, 0.44, 0.36)][i % 2], 0.05)
	# Kitchenette.
	b.box(Vector3(2.6, 0.55, -3.3), Vector3(2.6, 1.1, 1.0), Color(0.52, 0.5, 0.44))
	b.box(Vector3(2.6, 1.13, -3.3), Vector3(2.7, 0.08, 1.1), Color(0.64, 0.62, 0.56))
	b.box(Vector3(2.6, 1.28, -3.4), Vector3(0.5, 0.22, 0.4), Color(0.28, 0.3, 0.32))
	b.box(Vector3(1.7, 1.65, -3.6), Vector3(0.8, 0.95, 0.8), Color(0.76, 0.77, 0.76))
	# Rug, bookshelf, plant.
	b.box(Vector3(0.6, 0.02, 0.4), Vector3(3.2, 0.03, 2.4), Color(0.46, 0.32, 0.3))
	_shelf(b, -0.6, -3.75, 2.0, 1.9, 0.35, wood, 0.0, Color(0.48, 0.38, 0.28))
	b.cylinder(Vector3(3.6, 0.3, 3.0), 0.28, 0.24, 0.6, Color(0.5, 0.36, 0.26), 9)
	b.sphere_approx(Vector3(3.6, 1.0, 3.0), 0.5, Color(0.26, 0.4, 0.24), 4, 7)
	_inspect(rm, "kayo_diary", "Kayo's diary page", "Open on her desk", -1.8, 0.82, -3.05, 1.7, "kayo_diary", "", "photograph",
		"A notebook lying open on Kayo's desk. The page is dated the 13th. The handwriting is quick and pressed hard into the paper.",
		"13th. Pulled the sealed Harborlight file today. The evidence receipt says one hard drive — signed G. Yashiro. Storage never got it. When I told G. I had found the receipt, he went very quiet. He asked me to bury it. I said no.")
	_inspect(rm, "kayo_calendar", "Kayo's desk calendar", "Back wall, beside the kitchenette", 0.35, 1.95, -3.55, 1.7, "kayo_calendar", "", "photograph",
		"A wall calendar marked in two colours. The 14th is circled twice. A hand-written note sits in the square below.",
		"14th circled in red. In the square below, in Kayo's hand: 'Harborlight handover with G. — 21:30, Annex. Bring the receipt.'")
	_inspect(rm, "kayo_photos", "Photographs on the wall", "Kayo's living room", 4.15, 1.9, 1.2, 1.9, "", "m_kayo_photos", "examine",
		"A row of cheap clip frames beside the sofa. The same group of friends appears in each one.",
		"Four photographs from the old harbour festival. Kayo, laughing. Hiromi with a paper cup. Kenya looking at the camera. Gaku at the edge of the frame, half turned away. On the back: 'We were all going to leave Veyra. — K.'")
	_finish_room(rm, out)
	out.exits[out.exits.size() - 1]["label"] = "Leave Kayo's apartment"

func _build_sachiko(origins: Dictionary, out: Dictionary) -> void:
	var rm := _new_room("sachiko", origins, 10.0, 8.0, 3.2, Color(0.46, 0.36, 0.26), Color(0.66, 0.62, 0.52), Color(0.3, 0.24, 0.18))
	rm["out_inspects"] = out.inspects
	var b: WK.Batch = rm.b
	var g: WK.Batch = rm.g
	var wood := Color(0.4, 0.29, 0.2)
	_window_pane(rm, -2.2, 1.75, 3.88, 2.4, 1.6)
	_window_pane(rm, 2.2, 1.75, 3.88, 2.4, 1.6)
	for lx in [-2.6, 2.6]:
		_ceiling_lamp(rm, lx, 0.2, Color(1.0, 0.82, 0.6), 0.8, 7.5)
	# Framed clipping (inspect) on the left wall.
	b.box(Vector3(-4.86, 2.0, -1.3), Vector3(0.08, 0.9, 1.3), Color(0.26, 0.2, 0.14))
	b.box(Vector3(-4.8, 2.0, -1.3), Vector3(0.04, 0.7, 1.1), Color(0.84, 0.8, 0.68))
	b.box(Vector3(-4.77, 2.15, -1.3), Vector3(0.02, 0.14, 0.9), Color(0.24, 0.24, 0.24))
	for i in range(3):
		b.box(Vector3(-4.77, 1.88 - i * 0.1, -1.3), Vector3(0.02, 0.04, 0.86), Color(0.36, 0.36, 0.36))
	# Dining table with tea things.
	_table(b, 0.4, 0.76, -1.2, 2.2, 1.2, wood, Color(0.26, 0.2, 0.15))
	_chair(b, -0.8, -1.2, Color(0.3, 0.24, 0.2))
	_chair(b, 1.6, -1.2, Color(0.3, 0.24, 0.2))
	b.cylinder(Vector3(0.4, 0.85, -1.2), 0.1, 0.13, 0.18, Color(0.88, 0.86, 0.8), 10)
	b.box(Vector3(0.9, 0.82, -1.0), Vector3(0.36, 0.04, 0.46), Color(0.84, 0.8, 0.68), 0.2)
	# Armchair, fireplace, bookshelves.
	b.box(Vector3(-3.6, 0.45, 2.2), Vector3(1.2, 0.6, 1.1), Color(0.36, 0.28, 0.3))
	b.box(Vector3(-3.6, 0.9, 2.7), Vector3(1.2, 0.8, 0.2), Color(0.32, 0.25, 0.27))
	b.box(Vector3(-0.4, 0.7, -3.7), Vector3(2.0, 1.4, 0.5), Color(0.34, 0.3, 0.28))
	b.box(Vector3(-0.4, 0.4, -3.42), Vector3(0.9, 0.7, 0.1), Color(0.1, 0.08, 0.07))
	rm.lamps.box(Vector3(-0.4, 0.28, -3.36), Vector3(0.36, 0.2, 0.06), Color(1, 1, 1))
	b.box(Vector3(-0.4, 1.5, -3.85), Vector3(2.4, 0.12, 0.7), Color(0.28, 0.22, 0.18))
	_shelf(b, 3.9, -3.55, 3.4, 2.4, 0.4, wood, 0.0, Color(0.46, 0.36, 0.26))
	_shelf(b, 3.9, 3.3, 2.6, 2.0, 0.4, wood, 0.0, Color(0.46, 0.36, 0.26))
	b.box(Vector3(0.4, 0.02, 1.4), Vector3(4.0, 0.03, 2.6), Color(0.4, 0.3, 0.26))
	b.cylinder(Vector3(4.3, 0.3, 0.2), 0.28, 0.24, 0.6, Color(0.48, 0.34, 0.24), 9)
	b.sphere_approx(Vector3(4.3, 1.0, 0.2), 0.55, Color(0.28, 0.42, 0.26), 4, 7)
	_inspect(rm, "sachiko_clipping", "Framed newspaper clipping", "On the wall beside the table", -4.35, 2.0, -1.3, 1.9, "harborlight_clipping", "", "photograph",
		"A yellowed clipping in a cheap frame. The headline reads: HARBORLIGHT PROBE SHELVED AFTER EVIDENCE VANISHES. Someone has circled a name in pencil.",
		"HARBORLIGHT PROBE SHELVED AFTER EVIDENCE VANISHES. The inquiry into the Harborlight development collapsed last night after a hard drive of audit records could not be produced. Junior investigator G. Yashiro was praised by the board for 'recovering' the remaining files.")
	_finish_room(rm, out)
	out.exits[out.exits.size() - 1]["label"] = "Leave Sachiko's house"

func _build_annex(origins: Dictionary, out: Dictionary) -> void:
	var rm := _new_room("annex", origins, 18.0, 12.0, 4.0, Color(0.4, 0.38, 0.34), Color(0.58, 0.5, 0.4), Color(0.26, 0.22, 0.18))
	rm["out_inspects"] = out.inspects
	var b: WK.Batch = rm.b
	var g: WK.Batch = rm.g
	var wood := Color(0.38, 0.28, 0.2)
	var dark := Color(0.24, 0.2, 0.16)
	_window_pane(rm, 6.6, 2.9, -5.88, 3.0, 1.5)
	for lx in [-6.0, 0.0, 6.0]:
		_ceiling_lamp(rm, lx, -2.4, Color(0.9, 0.96, 0.92), 0.8, 9.0)
		_ceiling_lamp(rm, lx, 2.6, Color(0.9, 0.96, 0.92), 0.8, 9.0)
	# Front counter with register.
	b.box(Vector3(1.3, 0.55, 1.42), Vector3(4.2, 1.1, 1.1), wood)
	b.box(Vector3(1.3, 1.13, 1.42), Vector3(4.5, 0.08, 1.3), Color(0.58, 0.48, 0.36))
	rm.cols.append([Vector3(1.3, 0.6, 1.42), Vector3(4.2, 1.2, 1.1)])
	b.box(Vector3(1.3, 1.2, 1.42), Vector3(0.8, 0.13, 0.62), Color(0.24, 0.16, 0.12))
	b.box(Vector3(1.3, 1.28, 1.42), Vector3(0.72, 0.04, 0.54), Color(0.86, 0.82, 0.7), 0.08)
	b.box(Vector3(2.6, 1.34, 1.4), Vector3(0.4, 0.32, 0.34), Color(0.2, 0.22, 0.24))
	# Kayo's desk with archive request + receipt.
	_table(b, -4.1, 0.8, 0.1, 2.6, 1.3, wood, dark)
	b.box(Vector3(-4.75, 0.86, 0.05), Vector3(0.5, 0.03, 0.66), Color(0.84, 0.78, 0.56), 0.1)
	b.box(Vector3(-4.75, 0.89, 0.05), Vector3(0.4, 0.02, 0.56), Color(0.9, 0.86, 0.74), 0.1)
	b.box(Vector3(-3.45, 0.86, 0.16), Vector3(0.5, 0.04, 0.68), Color(0.62, 0.22, 0.2), -0.1)
	b.box(Vector3(-3.45, 0.9, 0.16), Vector3(0.4, 0.02, 0.56), Color(0.88, 0.84, 0.72), -0.1)
	b.box(Vector3(-3.0, 0.84, 0.7), Vector3(0.28, 0.04, 0.38), Color(0.2, 0.3, 0.32), 0.25)
	b.cylinder(Vector3(-2.95, 0.88, 0.18), 0.055, 0.055, 0.11, Color(0.8, 0.64, 0.38), 9)
	_chair(b, -4.6, 1.3, Color(0.2, 0.2, 0.21))
	rm.cols.append([Vector3(-4.1, 0.5, 0.1), Vector3(2.6, 1.0, 1.3)])
	# Tall archive stacks along both side walls and back.
	for i in range(4):
		_shelf(b, -8.4, -4.2 + i * 2.6, 1.0, 3.4, 2.2, Color(0.3, 0.28, 0.24), 0.0, Color(0.66, 0.56, 0.4))
		_shelf(b, 8.4, -4.2 + i * 2.6, 1.0, 3.4, 2.2, Color(0.3, 0.28, 0.24), 0.0, Color(0.66, 0.56, 0.4))
	for i in range(5):
		_shelf(b, -7.5 + i * 1.6, -5.6, 1.4, 3.0, 0.6, Color(0.3, 0.28, 0.24), 0.0, Color(0.62, 0.52, 0.38))
	# Bucket under leak, east of Kayo's desk (inspect).
	b.cylinder(Vector3(-7.05, 0.28, -1.62), 0.26, 0.3, 0.55, Color(0.5, 0.52, 0.54), 10)
	b.box(Vector3(-7.05, 0.02, -1.62), Vector3(0.7, 0.02, 0.7), Color(0.3, 0.36, 0.4))
	b.box(Vector3(-7.6, 0.5, -2.6), Vector3(1.0, 1.0, 0.9), Color(0.6, 0.5, 0.36), 0.1)
	b.box(Vector3(-7.45, 1.42, -2.5), Vector3(1.0, 0.9, 0.9), Color(0.56, 0.46, 0.34), -0.12)
	b.box(Vector3(-7.05, 3.98, -1.62), Vector3(1.8, 0.06, 1.8), Color(0.32, 0.28, 0.22))
	# Reading table.
	_table(b, 4.8, 0.76, 1.4, 2.0, 1.1, wood, dark)
	_chair(b, 4.1, 1.4, Color(0.22, 0.22, 0.23))
	_chair(b, 5.5, 1.4, Color(0.22, 0.22, 0.23))
	b.box(Vector3(4.8, 0.82, 1.4), Vector3(0.42, 0.04, 0.56), Color(0.8, 0.76, 0.64), 0.12)
	rm.cols.append([Vector3(4.8, 0.5, 1.4), Vector3(2.0, 1.0, 1.1)])
	_inspect(rm, "annex_access_log", "Night register", "Records Annex · front counter", 1.3, 1.07, 1.42, 2.0, "access_log", "", "photograph",
		"A heavy leather ledger bolted to the night desk. The last four lines are the night of the 14th. Two signatures read G. Yashiro: in at 21:31, out at 22:05.",
		"NIGHT REGISTER — 14th. 20:52 K. Hinazuki, out. 21:31 G. YASHIRO, in — 'records desk, file pick-up'. 22:05 G. YASHIRO, out. 22:40 J. Shiratori, rounds.")
	_inspect(rm, "annex_archive_request", "Harborlight archive request", "On Kayo's desk", -4.75, 0.86, 0.05, 1.7, "archive_request", "", "photograph",
		"A yellow records slip filled in by Kayo at 20:40. She requested sealed case 19-041, the Harborlight inquiry, under an evidence-audit order.",
		"ARCHIVE REQUEST · 14th, 20:40. Requester: K. Hinazuki. Case: 19-041 HARBORLIGHT (sealed). Authority: evidence-audit order. Item requested: one hard drive, audit records. Approved by: G. Yashiro.")
	_inspect(rm, "annex_harborlight_receipt", "Harborlight evidence receipt", "On Kayo's desk", -3.45, 0.86, 0.16, 1.6, "harborlight_receipt", "", "photograph",
		"A carbon-copy evidence receipt clipped to a red folder. One hard drive, signed for by G. Yashiro. The storage copy is stamped NOT RECEIVED.",
		"EVIDENCE RECEIPT · Case 19-041 Harborlight. Item: 1 x hard drive (audit records). Released to: G. Yashiro, 21:44, 14th. Storage copy: NOT RECEIVED. Signed: G. Yashiro.")
	_inspect(rm, "annex_bucket", "Bucket under the leak", "Records Annex · east stacks", -7.05, 0.35, -1.62, 1.85, "", "m_annex_bucket", "examine",
		"A grey bucket under a leak, surrounded by careful little puddles and a tower of shuffled archive boxes.",
		"A tin bucket catches a slow drip from a brown stain on the ceiling. The archive boxes beneath it have been moved three times and put back each time. Someone keeps trying to save the paperwork. Nobody has fixed the roof.")
	_finish_room(rm, out)
	out.exits[out.exits.size() - 1]["label"] = "Leave Records Annex"

func _build_medical(origins: Dictionary, out: Dictionary) -> void:
	var rm := _new_room("medical", origins, 24.0, 14.0, 4.0, Color(0.56, 0.62, 0.6), Color(0.76, 0.8, 0.78), Color(0.3, 0.42, 0.42))
	rm["out_inspects"] = out.inspects
	var b: WK.Batch = rm.b
	var g: WK.Batch = rm.g
	var white := Color(0.84, 0.86, 0.84)
	var steel := Color(0.56, 0.6, 0.62)
	for lx in [-8.0, 0.0, 8.0]:
		for lz in [-3.6, 2.6]:
			_ceiling_lamp(rm, lx, lz, Color(0.9, 0.98, 0.96), 0.9, 9.5)
	# Check-in counter with clipboard (inspect).
	b.box(Vector3(7.75, 0.55, -3.12), Vector3(4.4, 1.1, 1.1), Color(0.5, 0.58, 0.58))
	b.box(Vector3(7.75, 1.13, -3.12), Vector3(4.7, 0.08, 1.3), Color(0.72, 0.76, 0.74))
	rm.cols.append([Vector3(7.75, 0.6, -3.12), Vector3(4.4, 1.2, 1.1)])
	b.box(Vector3(7.75, 1.2, -3.12), Vector3(0.56, 0.05, 0.76), Color(0.44, 0.34, 0.24), 0.1)
	b.box(Vector3(7.75, 1.23, -3.12), Vector3(0.46, 0.02, 0.64), Color(0.88, 0.86, 0.78), 0.1)
	b.box(Vector3(9.4, 1.3, -3.2), Vector3(0.6, 0.34, 0.5), Color(0.24, 0.26, 0.28))
	g.box(Vector3(9.4, 1.42, -2.94), Vector3(0.46, 0.16, 0.04), Color(1, 1, 1))
	# ER bays with curtain rails, beds and IV stands.
	for i in range(3):
		var bx := -8.4 + i * 4.2
		b.box(Vector3(bx, 0.42, -4.2), Vector3(2.0, 0.5, 3.0), white)
		b.box(Vector3(bx, 0.72, -4.2), Vector3(1.9, 0.14, 2.9), Color(0.6, 0.72, 0.76))
		b.box(Vector3(bx, 0.86, -5.6), Vector3(1.6, 0.16, 0.4), white)
		b.box(Vector3(bx, 1.4, -5.72), Vector3(2.0, 2.6, 0.1), Color(0.46, 0.62, 0.64))
		b.cylinder(Vector3(bx + 1.3, 0.9, -5.2), 0.03, 0.03, 1.6, steel, 6)
		b.box(Vector3(bx + 1.3, 1.66, -5.2), Vector3(0.22, 0.3, 0.08), Color(0.8, 0.86, 0.9))
		b.box(Vector3(bx - 1.4, 2.2, -3.9), Vector3(0.06, 0.06, 2.4), steel)
		b.box(Vector3(bx - 1.4, 1.9, -4.6), Vector3(0.05, 0.6, 1.6), Color(0.54, 0.66, 0.68))
		rm.cols.append([Vector3(bx, 0.4, -4.2), Vector3(2.0, 0.8, 3.0)])
	# Waiting chairs.
	for i in range(4):
		b.box(Vector3(-9.8 + i * 0.9, 0.42, 4.2), Vector3(0.7, 0.08, 0.7), Color(0.36, 0.5, 0.52))
		b.box(Vector3(-9.8 + i * 0.9, 0.75, 4.55), Vector3(0.7, 0.6, 0.08), Color(0.36, 0.5, 0.52))
	# Pharmacy cabinets.
	for i in range(3):
		b.box(Vector3(10.6, 1.2, -0.8 + i * 2.0), Vector3(0.7, 2.4, 1.6), white)
		g.box(Vector3(10.22, 1.6, -0.8 + i * 2.0), Vector3(0.05, 0.8, 1.3), Color(1, 1, 1))
		for j in range(4):
			b.box(Vector3(10.2, 1.0 + (j % 2) * 0.7, -1.2 + i * 2.0 + (j / 2) * 0.7), Vector3(0.06, 0.22, 0.34), [Color(0.8, 0.4, 0.36), Color(0.4, 0.6, 0.76), Color(0.84, 0.8, 0.6)][j % 3])
	# Red cross emblem + signage.
	b.box(Vector3(0.0, 3.3, -6.82), Vector3(1.0, 0.3, 0.08), Color(0.72, 0.2, 0.18))
	b.box(Vector3(0.0, 3.3, -6.82), Vector3(0.3, 1.0, 0.08), Color(0.72, 0.2, 0.18))
	_window_pane(rm, -7.0, 1.8, 6.88, 5.0, 1.9)
	_window_pane(rm, 7.0, 1.8, 6.88, 5.0, 1.9)
	# Reception desk near entrance.
	_table(b, -3.0, 0.8, 4.0, 3.0, 1.0, Color(0.5, 0.58, 0.58), steel)
	b.box(Vector3(-3.0, 0.95, 4.0), Vector3(0.6, 0.4, 0.5), Color(0.24, 0.26, 0.28))
	_inspect(rm, "medical_triage_record", "ER triage clipboard", "On the check-in counter", 7.75, 0.87, -3.12, 1.8, "triage_record", "", "photograph",
		"A clipboard left on the corner of the check-in counter. One entry is dated the night of the 14th, 23:10. Six sutures, right palm, patient G. Yashiro.",
		"ER TRIAGE — 14th, 23:10. Patient: G. Yashiro, 31. Injury: deep laceration, right palm. Treatment: 6 sutures. Note: patient said he cut himself on a gate. Wound edges were clean and straight.")
	_finish_room(rm, out)
	out.exits[out.exits.size() - 1]["label"] = "Leave Medical Centre"

func _build_transit(origins: Dictionary, out: Dictionary) -> void:
	var rm := _new_room("transit", origins, 24.0, 16.0, 5.0, Color(0.42, 0.44, 0.45), Color(0.5, 0.52, 0.5), Color(0.24, 0.26, 0.28))
	rm["out_inspects"] = out.inspects
	var b: WK.Batch = rm.b
	var g: WK.Batch = rm.g
	var steel := Color(0.42, 0.46, 0.48)
	for lx in [-8.0, 0.0, 8.0]:
		_ceiling_lamp(rm, lx, -3.0, Color(0.86, 0.94, 1.0), 0.95, 10.5)
		_ceiling_lamp(rm, lx, 3.0, Color(0.86, 0.94, 1.0), 0.95, 10.5)
	# Steel columns.
	for cx in [-6.0, 0.0, 6.0]:
		for cz in [-4.0, 3.0]:
			b.box(Vector3(cx, 2.5, cz), Vector3(0.46, 5.0, 0.46), steel)
	# Ticket barriers / counters on the left.
	for i in range(4):
		b.box(Vector3(-10.2, 0.55, -3.0 + i * 2.0), Vector3(1.2, 1.1, 0.5), Color(0.36, 0.42, 0.46))
		b.box(Vector3(-10.2, 1.16, -3.0 + i * 2.0), Vector3(1.3, 0.08, 0.6), Color(0.62, 0.66, 0.68))
	# Departure board.
	b.box(Vector3(0.0, 3.6, -7.82), Vector3(9.0, 1.9, 0.14), Color(0.1, 0.12, 0.14))
	b.box(Vector3(0.0, 3.6, -7.72), Vector3(8.4, 1.5, 0.04), Color(0.12, 0.16, 0.18))
	for i in range(5):
		rm.lamps.box(Vector3(-3.2 + (i % 2) * 3.0, 4.0 - (i / 2) * 0.36, -7.66), Vector3(2.2, 0.08, 0.04), Color(0.7, 0.9, 1.0))
	# Camera monitor wall (Kenya's station) on the back right.
	for i in range(3):
		for j in range(2):
			b.box(Vector3(6.8 + i * 1.6, 2.0 + j * 1.0, -7.7), Vector3(1.3, 0.82, 0.1), Color(0.1, 0.12, 0.14))
			g.box(Vector3(6.8 + i * 1.6, 2.0 + j * 1.0, -7.62), Vector3(1.16, 0.68, 0.06), Color(0.6, 0.8, 0.86))
	_table(b, 7.4, 0.86, -6.6, 4.6, 1.0, Color(0.32, 0.36, 0.38), steel)
	for i in range(3):
		b.box(Vector3(5.8 + i * 1.6, 1.2, -6.8), Vector3(1.0, 0.5, 0.07), Color(0.1, 0.12, 0.14))
		g.box(Vector3(5.8 + i * 1.6, 1.2, -6.74), Vector3(0.88, 0.4, 0.04), Color(1, 1, 1))
	_chair(b, 7.4, -5.7, Color(0.18, 0.2, 0.22))
	rm.cols.append([Vector3(7.4, 0.6, -6.6), Vector3(4.6, 1.2, 1.0)])
	# Benches in the waiting hall.
	for i in range(3):
		var bx := -5.0 + i * 3.4
		b.box(Vector3(bx, 0.46, 4.4), Vector3(2.8, 0.1, 0.7), Color(0.4, 0.32, 0.24))
		b.box(Vector3(bx, 0.85, 4.72), Vector3(2.8, 0.6, 0.1), Color(0.4, 0.32, 0.24))
		b.box(Vector3(bx - 1.1, 0.22, 4.4), Vector3(0.12, 0.44, 0.6), steel)
		b.box(Vector3(bx + 1.1, 0.22, 4.4), Vector3(0.12, 0.44, 0.6), steel)
		rm.cols.append([Vector3(bx, 0.4, 4.4), Vector3(2.8, 0.8, 0.9)])
	# Platform exit gates (glass) on the right wall.
	for i in range(3):
		g.box(Vector3(11.82, 1.4, -1.5 + i * 1.6), Vector3(0.1, 2.6, 1.3), Color(1, 1, 1))
	# Info pillar & hanging signs.
	b.cylinder(Vector3(0.0, 1.4, 0.0), 0.5, 0.5, 2.8, Color(0.34, 0.4, 0.44), 12)
	b.cylinder(Vector3(0.0, 2.85, 0.0), 1.1, 1.1, 0.14, Color(0.28, 0.32, 0.36), 14)
	_finish_room(rm, out)
	out.exits[out.exits.size() - 1]["label"] = "Leave Central Station"

func _build_pump(origins: Dictionary, out: Dictionary) -> void:
	var rm := _new_room("pump", origins, 16.0, 11.0, 4.5, Color(0.38, 0.37, 0.34), Color(0.46, 0.44, 0.4), Color(0.22, 0.22, 0.21))
	rm["out_inspects"] = out.inspects
	var b: WK.Batch = rm.b
	var g: WK.Batch = rm.g
	var rust := Color(0.46, 0.3, 0.2)
	var steel := Color(0.42, 0.44, 0.44)
	_ceiling_lamp(rm, -4.0, 2.0, Color(1.0, 0.74, 0.44), 0.7, 9.0)
	_ceiling_lamp(rm, 4.0, 2.0, Color(1.0, 0.74, 0.44), 0.6, 8.0)
	# Amber lamp behind the gate.
	var gl := OmniLight3D.new()
	gl.position = Vector3(0, 2.6, -3.6)
	gl.light_color = Color(1.0, 0.62, 0.3)
	gl.light_energy = 1.1
	gl.omni_range = 7.5
	rm.root.add_child(gl)
	rm.lights.append(gl)
	rm.lamps.box(Vector3(0, 3.3, -3.6), Vector3(0.4, 0.14, 0.3), Color(1, 1, 1))
	# Reinforcement gate + chain-link partition across the rear hall (z=-1.85).
	for i in range(9):
		b.box(Vector3(-4.2 + i * 1.05, 1.5, -1.85), Vector3(0.08, 3.0, 0.08), steel)
	for i in range(5):
		b.box(Vector3(0.0, 0.3 + i * 0.66, -1.85), Vector3(8.4, 0.06, 0.06), steel)
	for i in range(3):
		b.box(Vector3(0.0, 0.9 + i * 0.7, -1.85), Vector3(0.07, 0.05, 0.05), steel.darkened(0.2))
	b.box(Vector3(0.0, 2.95, -1.85), Vector3(8.6, 0.12, 0.14), rust)
	b.box(Vector3(1.35, 1.1, -1.8), Vector3(0.14, 0.24, 0.14), Color(0.6, 0.56, 0.3))
	g.box(Vector3(0.0, 1.5, -1.85), Vector3(8.4, 2.9, 0.03), Color(0.6, 0.62, 0.6))
	rm.cols.append([Vector3(0, 1.5, -1.85), Vector3(8.6, 3.0, 0.16)])
	# Behind the gate: cot, blanket, water bottles, chain, scarf.
	b.box(Vector3(-2.2, 0.32, -4.0), Vector3(2.0, 0.4, 2.6), Color(0.3, 0.28, 0.26))
	b.box(Vector3(-2.2, 0.56, -4.0), Vector3(1.9, 0.12, 2.5), Color(0.52, 0.46, 0.4))
	b.box(Vector3(-2.2, 0.66, -4.9), Vector3(1.2, 0.12, 0.5), Color(0.36, 0.42, 0.5))
	for i in range(4):
		b.cylinder(Vector3(0.6 + i * 0.36, 0.28, -5.2), 0.08, 0.06, 0.42, Color(0.62, 0.76, 0.84), 8)
	b.cylinder(Vector3(2.4, 0.2, -4.4), 0.36, 0.36, 0.12, Color(0.72, 0.68, 0.58), 12)
	b.cylinder(Vector3(0.0, 0.16, -2.6), 0.5, 0.5, 0.1, Color(0.24, 0.24, 0.26), 12)
	b.box(Vector3(-0.1, 1.1, -1.78), Vector3(0.22, 1.0, 0.1), Color(0.62, 0.2, 0.18))
	# Pumps, pipes, drums in the front hall.
	for i in range(2):
		b.box(Vector3(-5.0 + i * 3.0, 0.8, 3.4), Vector3(2.2, 1.6, 1.6), Color(0.36, 0.44, 0.46))
		b.cylinder(Vector3(-5.0 + i * 3.0, 1.6, 3.4), 0.5, 0.5, 1.4, rust, 10, PI * 0.5)
		rm.cols.append([Vector3(-5.0 + i * 3.0, 0.8, 3.4), Vector3(2.2, 1.6, 1.6)])
	for i in range(3):
		b.cylinder(Vector3(5.6, 0.5, 2.2 + i * 1.0), 0.32, 0.32, 1.0, [rust, Color(0.34, 0.36, 0.38), Color(0.4, 0.34, 0.26)][i], 12)
	# Pipework along walls.
	b.cylinder(Vector3(0.0, 3.6, -5.4), 0.22, 0.22, 16.0, rust, 10, PI * 0.5)
	b.cylinder(Vector3(-7.55, 2.4, 0.0), 0.2, 0.2, 10.0, steel, 10)
	b.box(Vector3(0, 3.3, 1.0), Vector3(0.12, 0.5, 6.0), Color(0.2, 0.2, 0.2))
	rm.lamps.box(Vector3(0, 3.0, 1.0), Vector3(1.6, 0.1, 0.3), Color(1, 1, 1))
	# Exit sign over the front door.
	rm.lamps.box(Vector3(0, 3.1, 5.4), Vector3(1.2, 0.3, 0.1), Color(0.5, 1.0, 0.6))
	_inspect(rm, "pump_gate", "Reinforced pump room gate", "Pump Station 9 · rear hall", 0.0, 1.15, -1.85, 2.35, "pump_holding_evidence", "m_pump_gate", "examine",
		"A chain-link partition with a padlocked gate. A red scarf hangs from the chain. Beyond it, a cot and fresh water sit in the amber light.",
		"A red scarf is snagged on the chain. It is Kayo's. Behind the mesh: a narrow cot, a folded blanket, four bottles of water, a food bowl and a coil of heavy chain. Someone is being kept here. Someone has been paying the power bill.")
	_finish_room(rm, out)
	out.exits[out.exits.size() - 1]["label"] = "Leave Pump Station 9"
