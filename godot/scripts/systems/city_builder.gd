extends RefCounted

## Builds the coastal city of Veyra: roads, districts, landmark architecture,
## filler buildings, harbour, greenery, street furniture and lighting.

const WK = preload("res://scripts/systems/world_kit.gd")

var rng := RandomNumberGenerator.new()
var solid: WK.Batch
var glass: WK.Batch
var lamps: WK.Batch
var city: Node3D
var opaque_mat: StandardMaterial3D
var glass_mat: StandardMaterial3D
var lamp_mat: StandardMaterial3D
var water_mat: StandardMaterial3D
var colliders: Array = []
var lamp_lights: Array = []
var road_segments: Array = []
var landmark_rects: Array = []

const ROADS := [
	# [x1, z1, x2, z2, width]
	[-175.0, 0.0, 175.0, 0.0, 12.0],
	[0.0, -90.0, 0.0, 172.0, 12.0],
	[-80.0, -90.0, 176.0, -90.0, 10.0],
	[84.0, -110.0, 84.0, 172.0, 10.0],
	[-175.0, 90.0, 175.0, 90.0, 10.0],
	[-84.0, 0.0, -84.0, 172.0, 10.0],
	[60.0, 104.0, 172.0, 104.0, 9.0],
	[126.0, 58.0, 174.0, 58.0, 8.0],
	[144.0, 58.0, 144.0, 62.0, 7.0],
]

func build(root: Node3D, mats: Dictionary) -> Dictionary:
	rng.seed = 20260101
	opaque_mat = mats["opaque"]
	glass_mat = mats["glass"]
	lamp_mat = mats["lamp"]
	water_mat = mats["water"]
	city = Node3D.new()
	city.name = "City"
	root.add_child(city)
	solid = WK.Batch.new()
	glass = WK.Batch.new()
	lamps = WK.Batch.new()
	for r in ROADS:
		road_segments.append(r)
	colliders.append([Vector3(0, -0.3, 0), Vector3(400, 0.6, 440)])
	_build_ground_and_sea()
	_build_roads()
	_build_landmarks()
	_build_filler_buildings()
	_build_harbour()
	_build_greenery_and_streets()
	_build_street_lights()
	_build_surroundings()
	solid.commit(city, opaque_mat, "CitySolid")
	glass.commit(city, glass_mat, "CityWindows")
	lamps.commit(city, lamp_mat, "CityLamps")
	WK.add_collider_boxes(city, colliders)
	return {"colliders": colliders, "lamp_lights": lamp_lights, "road_segments": road_segments, "city": city}

# --------------------------------- ground ---------------------------------

func _build_ground_and_sea() -> void:
	# Earthy mainland.
	solid.box(Vector3(0, -0.3, 0), Vector3(400, 0.6, 440), Color(0.24, 0.29, 0.2))
	# Coast shelf and quay wall on the east side.
	solid.box(Vector3(178, 0.1, 0), Vector3(6, 1.4, 440), Color(0.42, 0.4, 0.36))
	solid.box(Vector3(181.2, 0.85, 0), Vector3(0.5, 0.25, 440), Color(0.55, 0.52, 0.46))
	# Sea.
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(180, 460)
	sea.mesh = plane
	sea.material_override = water_mat
	sea.position = Vector3(268, -0.05, 0)
	sea.name = "Sea"
	city.add_child(sea)
	# Distant hills (low-poly cones/spheres) to close the horizon.
	var hill_col := Color(0.2, 0.27, 0.22)
	var hills := [
		Vector3(-190, -8, -170), Vector3(-210, -12, -60), Vector3(-200, -10, 80),
		Vector3(-180, -9, 190), Vector3(-60, -10, 200), Vector3(70, -11, 205),
		Vector3(150, -9, -190), Vector3(-110, -10, -200),
	]
	for hp in hills:
		solid.sphere_approx(hp, 46.0, hill_col, 5, 9)
		solid.sphere_approx(hp + Vector3(22, 4, 10), 30.0, Color(0.23, 0.3, 0.24), 4, 8)

func _build_roads() -> void:
	for r in road_segments:
		var x1: float = r[0]
		var z1: float = r[1]
		var x2: float = r[2]
		var z2: float = r[3]
		var w: float = r[4]
		var horizontal: bool = abs(x2 - x1) > abs(z2 - z1)
		var cx := (x1 + x2) * 0.5
		var cz := (z1 + z2) * 0.5
		var length: float = abs(x2 - x1) if horizontal else abs(z2 - z1)
		var size := Vector3(length, 0.08, w) if horizontal else Vector3(w, 0.08, length)
		solid.box(Vector3(cx, 0.04, cz), size, Color(0.16, 0.17, 0.19))
		# Sidewalk strips either side.
		var sw_size := Vector3(length, 0.14, 2.2) if horizontal else Vector3(2.2, 0.14, length)
		if horizontal:
			solid.box(Vector3(cx, 0.07, z1 + w * 0.5 + 1.1), sw_size, Color(0.44, 0.43, 0.4))
			solid.box(Vector3(cx, 0.07, z1 - w * 0.5 - 1.1), sw_size, Color(0.44, 0.43, 0.4))
		else:
			solid.box(Vector3(x1 + w * 0.5 + 1.1, 0.07, cz), sw_size, Color(0.44, 0.43, 0.4))
			solid.box(Vector3(x1 - w * 0.5 - 1.1, 0.07, cz), sw_size, Color(0.44, 0.43, 0.4))
		# Dashed centre line.
		var dash := 3.2
		var gap := 2.8
		var t := 0.0
		while t < length:
			var mid := t + dash * 0.5
			if horizontal:
				solid.box(Vector3(min(x1, x2) + mid, 0.09, z1), Vector3(dash, 0.02, 0.22), Color(0.78, 0.7, 0.48))
			else:
				solid.box(Vector3(x1, 0.09, min(z1, z2) + mid), Vector3(0.22, 0.02, dash), Color(0.78, 0.7, 0.48))
			t += dash + gap

func _on_road(x: float, z: float, margin: float = 0.0) -> bool:
	for r in road_segments:
		var x1: float = r[0]
		var z1: float = r[1]
		var x2: float = r[2]
		var z2: float = r[3]
		var hw: float = float(r[4]) * 0.5 + 2.0 + margin
		if abs(x2 - x1) > abs(z2 - z1):
			if z >= z1 - hw and z <= z1 + hw and x >= min(x1, x2) - hw and x <= max(x1, x2) + hw:
				return true
		else:
			if x >= x1 - hw and x <= x1 + hw and z >= min(z1, z2) - hw and z <= max(z1, z2) + hw:
				return true
	return false

func _in_rect(x: float, z: float, rect: Array, pad: float = 0.0) -> bool:
	return x >= float(rect[0]) - pad and x <= float(rect[1]) + pad and z >= float(rect[2]) - pad and z <= float(rect[3]) + pad

# ------------------------------ architecture ------------------------------

func _add_collider(x0: float, x1: float, z0: float, z1: float, h: float = 8.0) -> void:
	colliders.append([Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5), Vector3(abs(x1 - x0), h, abs(z1 - z0))])

func _windows_face(cx: float, cz: float, face: String, width: float, y0: float, floors: int, floor_h: float, cols: int, win_w: float = 1.1, win_h: float = 1.35) -> void:
	for f in range(floors):
		var wy := y0 + float(f) * floor_h + floor_h * 0.5
		for c in range(cols):
			var off := (float(c) + 0.5) / float(cols) * width - width * 0.5
			var p := Vector3.ZERO
			var s := Vector3.ZERO
			match face:
				"n":
					p = Vector3(cx + off, wy, cz - 0.06)
					s = Vector3(win_w, win_h, 0.1)
				"s":
					p = Vector3(cx + off, wy, cz + 0.06)
					s = Vector3(win_w, win_h, 0.1)
				"w":
					p = Vector3(cx - 0.06, wy, cz + off)
					s = Vector3(0.1, win_h, win_w)
				"e":
					p = Vector3(cx + 0.06, wy, cz + off)
					s = Vector3(0.1, win_h, win_w)
			glass.box(p, s, Color(1, 1, 1))

func _make_building(x0: float, x1: float, z0: float, z1: float, h: float, body: Color, style: String = "flat") -> void:
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var w: float = abs(x1 - x0)
	var d: float = abs(z1 - z0)
	# Ground band + upper body.
	solid.box(Vector3(cx, 0.25, cz), Vector3(w, 0.5, d), body.darkened(0.18))
	if h > 4.0:
		solid.box(Vector3(cx, 0.75 + (h - 1.5) * 0.5, cz), Vector3(w - 0.2, h - 1.5, d - 0.2), body)
	else:
		solid.box(Vector3(cx, h * 0.5, cz), Vector3(w, h, d), body)
	# Floor trim bands.
	var floors: int = int(max(1.0, (h - 2.2) / 3.2))
	for f in range(1, floors + 1):
		var ty := 2.0 + float(f) * 3.0
		if ty < h - 0.4:
			solid.box(Vector3(cx, ty, cz), Vector3(w + 0.12, 0.16, d + 0.12), body.darkened(0.12))
	# Windows on every face.
	var n_cols: int = int(max(1, int(w / 2.7)))
	var e_cols: int = int(max(1, int(d / 2.7)))
	var upper_floors: int = int(max(0, floors - 1))
	if upper_floors > 0:
		_windows_face(cx, z0, "n", w - 1.2, 3.0, upper_floors, 3.0, n_cols)
		_windows_face(cx, z1, "s", w - 1.2, 3.0, upper_floors, 3.0, n_cols)
		_windows_face(x0, cz, "w", d - 1.2, 3.0, upper_floors, 3.0, e_cols)
		_windows_face(x1, cz, "e", d - 1.2, 3.0, upper_floors, 3.0, e_cols)
	# Shopfront glass on ground floor.
	var shop_cols: int = int(max(1, int(w / 4.0)))
	for c in range(shop_cols):
		var off := (float(c) + 0.5) / float(shop_cols) * (w - 2.0) - (w - 2.0) * 0.5
		glass.box(Vector3(cx + off, 1.35, z0 - 0.06), Vector3(min(1.8, w / shop_cols - 0.6), 1.5, 0.1), Color(1, 1, 1))
		glass.box(Vector3(cx + off, 1.35, z1 + 0.06), Vector3(min(1.8, w / shop_cols - 0.6), 1.5, 0.1), Color(1, 1, 1))
	# Roof.
	if style == "pitched":
		var roof_col := body.darkened(0.32)
		var slope := Vector3(0.62, 0, 0)
		solid.box(Vector3(cx, h + 0.35, cz - d * 0.25), Vector3(w + 0.7, 0.16, d * 0.58), roof_col, 0.0, Basis(Vector3.RIGHT, -0.52))
		solid.box(Vector3(cx, h + 0.35, cz + d * 0.25), Vector3(w + 0.7, 0.16, d * 0.58), roof_col, 0.0, Basis(Vector3.RIGHT, 0.52))
		solid.box(Vector3(cx, h + 0.85, cz), Vector3(w + 0.8, 0.16, 0.3), roof_col.darkened(0.1))
	elif style == "industrial":
		solid.box(Vector3(cx, h + 0.06, cz), Vector3(w + 0.3, 0.16, d + 0.3), Color(0.32, 0.33, 0.33))
		solid.box(Vector3(x0 + 1.4, h + 1.4, cz), Vector3(0.9, 2.6, 0.9), Color(0.3, 0.3, 0.31))
	else:
		# Parapet + rooftop units.
		solid.box(Vector3(cx, h + 0.2, z0 + 0.2), Vector3(w + 0.2, 0.5, 0.4), body.darkened(0.2))
		solid.box(Vector3(cx, h + 0.2, z1 - 0.2), Vector3(w + 0.2, 0.5, 0.4), body.darkened(0.2))
		solid.box(Vector3(x0 + 0.2, h + 0.2, cz), Vector3(0.4, 0.5, d + 0.2), body.darkened(0.2))
		solid.box(Vector3(x1 - 0.2, h + 0.2, cz), Vector3(0.4, 0.5, d + 0.2), body.darkened(0.2))
		var units := 1 + int(w / 9.0)
		for u in range(units):
			var ux := x0 + (float(u) + 0.5) * w / float(units)
			solid.box(Vector3(ux, h + 0.6, cz + rng.randf_range(-d * 0.2, d * 0.2)), Vector3(1.6, 0.9, 1.4), body.darkened(0.28))
	_add_collider(x0, x1, z0, z1, h)

func _door_frame(x: float, z: float, face: String = "s") -> void:
	solid.box(Vector3(x, 1.25, z), Vector3(1.6, 2.5, 0.25), Color(0.18, 0.16, 0.14))
	solid.box(Vector3(x, 1.2, z + (0.08 if face == "s" else -0.08)), Vector3(1.2, 2.2, 0.16), Color(0.36, 0.24, 0.16))
	lamps.box(Vector3(x, 2.75, z + (0.3 if face == "s" else -0.3)), Vector3(0.5, 0.12, 0.2), Color(1, 1, 1))

func _build_landmarks() -> void:
	# --- Police HQ (central, door at 8, 17.3) ---
	var hq := [2.0, 30.0, 18.0, 44.0]
	landmark_rects.append(hq)
	_make_building(hq[0], hq[1], hq[2], hq[3], 15.0, Color(0.5, 0.49, 0.45), "flat")
	# colonnade + steps + plaza
	for i in range(5):
		solid.box(Vector3(5.0 + i * 5.6, 3.0, 17.2), Vector3(0.9, 6.0, 0.9), Color(0.58, 0.56, 0.5))
	solid.box(Vector3(16.0, 6.2, 17.2), Vector3(25.0, 0.8, 1.8), Color(0.55, 0.53, 0.48))
	solid.box(Vector3(9.0, 0.12, 12.0), Vector3(26.0, 0.24, 11.0), Color(0.4, 0.39, 0.36))
	solid.box(Vector3(9.0, 0.2, 16.0), Vector3(10.0, 0.4, 2.4), Color(0.48, 0.47, 0.43))
	_door_frame(8.0, 17.9)
	WK.label(city, "VEYRA METROPOLITAN POLICE HQ", Vector3(16.0, 7.6, 16.5), 0.0, 1.0, Color(0.86, 0.8, 0.62), 96, 0.012)
	WK.label(city, "CASE 24-117 · CRIMINAL INVESTIGATIONS", Vector3(16.0, 6.8, 16.5), 0.0, 1.0, Color(0.62, 0.66, 0.68), 56, 0.012)
	# flagpole
	solid.cylinder(Vector3(3.0, 6.0, 12.0), 0.08, 0.06, 12.0, Color(0.6, 0.6, 0.58), 8)
	solid.box(Vector3(4.2, 11.0, 12.0), Vector3(2.0, 1.2, 0.06), Color(0.35, 0.4, 0.5))

	# --- Halcyon Cafe & Print (door at -32, 10.7) ---
	var cafe := [-46.0, -20.0, 11.4, 27.0]
	landmark_rects.append(cafe)
	_make_building(cafe[0], cafe[1], cafe[2], cafe[3], 6.4, Color(0.5, 0.34, 0.26), "flat")
	for i in range(7):
		solid.box(Vector3(-44.0 + i * 3.4, 3.0, 10.6), Vector3(2.6, 0.14, 1.8), Color(0.7, 0.38, 0.28) if i % 2 == 0 else Color(0.82, 0.74, 0.58), 0.0, Basis(Vector3.RIGHT, 0.28))
	_door_frame(-32.0, 11.3)
	glass.box(Vector3(-38.0, 1.5, 11.3), Vector3(6.0, 1.9, 0.12), Color(1, 1, 1))
	glass.box(Vector3(-25.5, 1.5, 11.3), Vector3(5.0, 1.9, 0.12), Color(1, 1, 1))
	WK.label(city, "HALCYON CAFE & PRINT", Vector3(-33.0, 4.9, 10.9), 0.0, 1.0, Color(0.95, 0.86, 0.66), 88, 0.011)
	# small tables outside
	for t in range(2):
		solid.cylinder(Vector3(-37.0 + t * 4.2, 0.42, 9.0), 0.08, 0.08, 0.84, Color(0.25, 0.25, 0.26), 8)
		solid.cylinder(Vector3(-37.0 + t * 4.2, 0.88, 9.0), 0.65, 0.65, 0.08, Color(0.55, 0.42, 0.3), 12)

	# --- Kayo's apartment block (door at -100, 63.3) ---
	var apt := [-108.0, -92.0, 63.8, 82.0]
	landmark_rects.append(apt)
	_make_building(apt[0], apt[1], apt[2], apt[3], 13.6, Color(0.63, 0.55, 0.44), "flat")
	for f in range(4):
		for c in range(2):
			var bx := -104.5 + c * 9.0
			solid.box(Vector3(bx, 3.2 + f * 3.2, 63.3), Vector3(4.6, 0.16, 1.3), Color(0.5, 0.44, 0.36))
			solid.box(Vector3(bx, 3.9 + f * 3.2, 62.75), Vector3(4.6, 0.9, 0.1), Color(0.32, 0.3, 0.28))
	_door_frame(-100.0, 64.2)
	solid.box(Vector3(-98.15, 1.5, 63.7), Vector3(0.5, 0.7, 0.14), Color(0.42, 0.36, 0.26))
	WK.label(city, "HINAZUKI HOUSE", Vector3(-100.0, 3.0, 63.62), 0.0, 1.0, Color(0.86, 0.8, 0.64), 72, 0.011)
	# front steps + winter garden
	solid.box(Vector3(-100.0, 0.16, 62.6), Vector3(6.0, 0.3, 2.4), Color(0.45, 0.44, 0.4))

	# --- Sachiko's house (door at -132, 100.6) ---
	var house := [-142.0, -124.0, 101.2, 114.0]
	landmark_rects.append(house)
	_make_building(house[0], house[1], house[2], house[3], 5.2, Color(0.7, 0.64, 0.52), "pitched")
	_door_frame(-132.0, 101.9)
	# porch + garden fence
	solid.box(Vector3(-132.0, 2.4, 100.4), Vector3(4.6, 0.18, 2.2), Color(0.36, 0.28, 0.22), 0.0, Basis(Vector3.RIGHT, 0.2))
	for i in range(6):
		solid.box(Vector3(-141.0 + i * 1.8, 0.55, 99.6), Vector3(0.14, 1.1, 0.14), Color(0.85, 0.83, 0.76))
	solid.box(Vector3(-136.5, 0.85, 99.6), Vector3(9.0, 0.12, 0.1), Color(0.85, 0.83, 0.76))
	WK.label(city, "FUJINUMA", Vector3(-135.0, 2.9, 100.6), 0.0, 1.0, Color(0.88, 0.82, 0.66), 72, 0.011)

	# --- Municipal Records Annex (door at 101, 110.3) ---
	var annex := [88.0, 114.0, 110.8, 131.0]
	landmark_rects.append(annex)
	_make_building(annex[0], annex[1], annex[2], annex[3], 12.0, Color(0.44, 0.35, 0.29), "flat")
	_door_frame(101.0, 110.7)
	solid.box(Vector3(101.0, 0.15, 109.2), Vector3(10.0, 0.3, 3.2), Color(0.46, 0.44, 0.4))
	solid.box(Vector3(93.0, 6.4, 110.9), Vector3(10.0, 0.9, 0.2), Color(0.28, 0.24, 0.2))
	WK.label(city, "MUNICIPAL RECORDS ANNEX", Vector3(101.0, 8.6, 110.6), 0.0, 1.0, Color(0.85, 0.79, 0.62), 92, 0.011)
	# Memorial for Kayo: flowers, candles, poster on a small rail (inspectable in world_builder).
	_build_memorial(86.5, 108.6)

	# --- Veyra Medical Centre (door at 0, -113.5) ---
	var med := [-18.0, 18.0, -137.0, -114.0]
	landmark_rects.append(med)
	_make_building(med[0], med[1], med[2], med[3], 12.6, Color(0.72, 0.75, 0.72), "flat")
	_door_frame(0.0, -113.8, "n")
	solid.box(Vector3(0.0, 0.14, -112.0), Vector3(12.0, 0.3, 4.0), Color(0.5, 0.49, 0.46))
	# Red cross sign, stacked boxes.
	solid.box(Vector3(-9.0, 7.2, -113.85), Vector3(2.2, 0.7, 0.16), Color(0.72, 0.2, 0.18))
	solid.box(Vector3(-9.0, 7.2, -113.85), Vector3(0.7, 2.2, 0.16), Color(0.72, 0.2, 0.18))
	WK.label(city, "VEYRA MEDICAL CENTRE", Vector3(4.0, 5.6, -113.8), 0.0, 1.0, Color(0.28, 0.34, 0.36), 88, 0.011)
	WK.label(city, "EMERGENCY", Vector3(0.0, 3.6, -113.8), 0.0, 1.0, Color(0.62, 0.22, 0.2), 64, 0.011)
	# Ambulance bay canopy.
	solid.box(Vector3(-13.0, 4.0, -110.0), Vector3(8.0, 0.3, 7.0), Color(0.6, 0.62, 0.62))
	for px in [-16.4, -9.6]:
		solid.box(Vector3(px, 2.0, -107.0), Vector3(0.24, 4.0, 0.24), Color(0.4, 0.42, 0.43))

	# --- Veyra Central Station (door at 106.3, -28) ---
	var station := [92.0, 124.0, -52.0, -28.6]
	landmark_rects.append(station)
	_make_building(station[0], station[1], station[2], station[3], 10.4, Color(0.38, 0.44, 0.46), "flat")
	_door_frame(106.3, -28.3)
	solid.box(Vector3(108.0, 0.12, -19.0), Vector3(40.0, 0.24, 19.0), Color(0.38, 0.38, 0.37))
	# Clock tower.
	solid.box(Vector3(96.0, 11.0, -30.5), Vector3(5.0, 22.0, 5.0), Color(0.46, 0.42, 0.36))
	solid.box(Vector3(96.0, 22.4, -30.5), Vector3(5.8, 0.7, 5.8), Color(0.3, 0.28, 0.26))
	lamps.box(Vector3(96.0, 16.5, -27.95), Vector3(2.4, 2.4, 0.14), Color(1, 1, 1))
	solid.box(Vector3(96.0, 16.5, -27.86), Vector3(0.16, 1.9, 0.1), Color(0.1, 0.1, 0.1))
	solid.box(Vector3(96.4, 16.9, -27.86), Vector3(1.1, 0.16, 0.1), Color(0.1, 0.1, 0.1))
	WK.label(city, "VEYRA CENTRAL STATION", Vector3(110.0, 8.0, -28.3), 0.0, 1.0, Color(0.9, 0.84, 0.66), 92, 0.011)
	# Platform + tracks east of the station.
	for tr in range(2):
		var tz := -38.0 - tr * 5.0
		solid.box(Vector3(148.0, 0.16, tz), Vector3(52.0, 0.12, 0.26), Color(0.36, 0.35, 0.34))
		solid.box(Vector3(148.0, 0.16, tz - 1.4), Vector3(52.0, 0.12, 0.26), Color(0.36, 0.35, 0.34))
		for sl in range(14):
			solid.box(Vector3(124.0 + sl * 3.8, 0.08, tz - 0.7), Vector3(0.5, 0.12, 3.2), Color(0.28, 0.22, 0.17))
	solid.box(Vector3(146.0, 0.35, -31.0), Vector3(46.0, 0.5, 4.0), Color(0.5, 0.49, 0.45))
	solid.box(Vector3(148.0, 3.3, -33.5), Vector3(44.0, 0.2, 9.0), Color(0.3, 0.32, 0.33))
	for i in range(6):
		solid.box(Vector3(128.0 + i * 8.0, 1.9, -33.5), Vector3(0.2, 2.8, 0.2), Color(0.3, 0.31, 0.32))
	# parked train silhouette beside platform
	solid.box(Vector3(154.0, 2.2, -43.7), Vector3(30.0, 2.8, 2.8), Color(0.55, 0.26, 0.22))
	solid.box(Vector3(154.0, 3.75, -43.7), Vector3(29.0, 0.3, 2.5), Color(0.4, 0.4, 0.42))
	for c in range(6):
		glass.box(Vector3(142.0 + c * 4.6, 2.5, -42.28), Vector3(2.4, 1.0, 0.1), Color(1, 1, 1))

	# --- Pump Station 9 (door at 144, 62.5) ---
	var pump := [133.0, 155.0, 63.0, 82.0]
	landmark_rects.append(pump)
	_make_building(pump[0], pump[1], pump[2], pump[3], 8.2, Color(0.4, 0.38, 0.35), "industrial")
	for i in range(10):
		solid.box(Vector3(134.0 + i * 2.2, 4.2, 62.92), Vector3(0.16, 8.0, 0.12), Color(0.32, 0.31, 0.29))
	_door_frame(144.0, 63.2, "n")
	# Storage tanks, chimney and pipework.
	solid.cylinder(Vector3(161.0, 3.8, 74.0), 5.0, 5.0, 7.6, Color(0.5, 0.47, 0.4), 14)
	solid.cylinder(Vector3(161.0, 8.2, 74.0), 5.15, 1.5, 1.4, Color(0.36, 0.34, 0.3), 14)
	solid.cylinder(Vector3(161.0, 3.8, 62.0), 4.0, 4.0, 7.6, Color(0.47, 0.44, 0.38), 14)
	solid.cylinder(Vector3(161.0, 8.1, 62.0), 4.1, 1.2, 1.2, Color(0.36, 0.34, 0.3), 14)
	solid.cylinder(Vector3(128.5, 9.0, 78.0), 0.9, 0.7, 18.0, Color(0.38, 0.3, 0.26), 10)
	solid.box(Vector3(144.0, 2.0, 63.3), Vector3(3.0, 0.3, 0.3), Color(0.52, 0.42, 0.28))
	solid.cylinder(Vector3(131.0, 1.2, 66.0), 0.3, 0.3, 2.4, Color(0.42, 0.36, 0.28), 8)
	WK.label(city, "PUMP STATION 9", Vector3(144.0, 5.4, 62.95), 0.0, 1.0, Color(0.86, 0.78, 0.56), 96, 0.012)
	WK.label(city, "VEYRA WATER BOARD · NO PUBLIC ACCESS", Vector3(144.0, 4.6, 62.95), 0.0, 1.0, Color(0.64, 0.6, 0.5), 48, 0.012)
	# Fence posts along the yard.
	for i in range(8):
		solid.box(Vector3(130.0 + i * 3.6, 0.9, 60.6), Vector3(0.12, 1.8, 0.12), Color(0.34, 0.35, 0.35))
	solid.box(Vector3(142.6, 1.55, 60.6), Vector3(25.0, 0.08, 0.08), Color(0.4, 0.41, 0.41))

func _build_memorial(x: float, z: float) -> void:
	solid.box(Vector3(x, 0.35, z), Vector3(2.6, 0.7, 1.0), Color(0.32, 0.3, 0.28))
	for i in range(6):
		var fx := x - 1.0 + i * 0.4
		solid.box(Vector3(fx, 0.82, z + 0.1), Vector3(0.2, 0.3, 0.2), [Color(0.85, 0.75, 0.55), Color(0.72, 0.32, 0.3), Color(0.8, 0.78, 0.7)][i % 3])
	lamps.box(Vector3(x - 0.9, 0.78, z - 0.15), Vector3(0.1, 0.18, 0.1), Color(1, 1, 1))
	lamps.box(Vector3(x + 0.8, 0.78, z - 0.15), Vector3(0.1, 0.18, 0.1), Color(1, 1, 1))
	solid.box(Vector3(x, 1.35, z - 0.1), Vector3(0.8, 1.0, 0.08), Color(0.88, 0.84, 0.74))
	solid.box(Vector3(x, 1.5, z - 0.2), Vector3(0.6, 0.2, 0.1), Color(0.2, 0.2, 0.22))

# --------------------------- filler architecture ---------------------------

func _build_filler_buildings() -> void:
	var palette := [
		Color(0.56, 0.5, 0.42), Color(0.48, 0.42, 0.38), Color(0.6, 0.56, 0.48),
		Color(0.44, 0.42, 0.4), Color(0.55, 0.46, 0.36), Color(0.5, 0.48, 0.44),
	]
	var areas := [
		# [cx, cz, span_x, span_z, count, min_h, max_h, style]
		[-44.0, 40.0, 54.0, 34.0, 7, 7.0, 15.0, "flat"],   # central south
		[50.0, 40.0, 44.0, 34.0, 6, 8.0, 17.0, "flat"],    # central east
		[-44.0, -40.0, 52.0, 38.0, 6, 7.0, 14.0, "flat"],  # central north
		[46.0, -44.0, 40.0, 36.0, 5, 6.0, 12.0, "flat"],
		[-46.0, -112.0, 46.0, 30.0, 5, 6.0, 10.0, "flat"],# medical
		[48.0, -120.0, 46.0, 36.0, 5, 5.0, 9.0, "pitched"],
		[-126.0, 34.0, 64.0, 36.0, 7, 5.0, 8.0, "pitched"],# residential north
		[-124.0, 140.0, 68.0, 40.0, 7, 5.0, 8.0, "pitched"],# residential south
		[10.0, 124.0, 56.0, 44.0, 6, 6.0, 11.0, "flat"],  # between central & records
		[44.0, 140.0, 40.0, 34.0, 4, 5.0, 9.0, "flat"],
		[132.0, -120.0, 52.0, 46.0, 6, 5.0, 9.0, "industrial"], # transit south
		[132.0, 24.0, 52.0, 46.0, 6, 5.0, 10.0, "industrial"],  # transit north
		[130.0, 140.0, 52.0, 42.0, 4, 5.0, 8.0, "industrial"],
	]
	for a in areas:
		var placed := 0
		var tries := 0
		while placed < int(a[4]) and tries < 80:
			tries += 1
			var w := rng.randf_range(8.0, 15.0)
			var d := rng.randf_range(7.0, 13.0)
			var x0 := float(a[0]) + rng.randf_range(-float(a[2]) * 0.5, float(a[2]) * 0.5 - w)
			var z0 := float(a[1]) + rng.randf_range(-float(a[3]) * 0.5, float(a[3]) * 0.5 - d)
			var x1 := x0 + w
			var z1 := z0 + d
			var cx := (x0 + x1) * 0.5
			var cz := (z0 + z1) * 0.5
			if x1 > 172.0 or x0 < -170.0:
				continue
			if _on_road(cx, cz, max(w, d) * 0.5):
				continue
			if _overlaps_any(x0, x1, z0, z1, 3.0):
				continue
			var h := rng.randf_range(float(a[5]), float(a[6]))
			var col: Color = palette[rng.randi_range(0, palette.size() - 1)]
			_make_building(x0, x1, z0, z1, h, col, str(a[7]))
			landmark_rects.append([x0, x1, z0, z1])
			# occasional awning
			if rng.randf() < 0.5 and str(a[7]) == "flat":
				solid.box(Vector3(cx, 2.9, z0 - 0.7), Vector3(w * 0.6, 0.12, 1.4), Color(0.36, 0.46, 0.44), 0.0, Basis(Vector3.RIGHT, 0.22))
			placed += 1

func _overlaps_any(x0: float, x1: float, z0: float, z1: float, pad: float = 0.0) -> bool:
	for r in landmark_rects:
		if x0 < float(r[1]) + pad and x1 > float(r[0]) - pad and z0 < float(r[3]) + pad and z1 > float(r[2]) - pad:
			return true
	return false

# --------------------------------- harbour ---------------------------------

func _build_harbour() -> void:
	# Wooden pier reaching into the sea.
	var pier_col := Color(0.36, 0.28, 0.2)
	solid.box(Vector3(190.0, 0.5, 70.0), Vector3(28.0, 0.3, 4.0), pier_col)
	for i in range(8):
		solid.cylinder(Vector3(178.0 + i * 3.6, 0.2, 68.4), 0.18, 0.18, 1.6, pier_col.darkened(0.2), 6)
		solid.cylinder(Vector3(178.0 + i * 3.6, 0.2, 71.6), 0.18, 0.18, 1.6, pier_col.darkened(0.2), 6)
	# Fishing boat moored at the pier.
	_boat(Vector3(190.0, 0.2, 64.5), 0.0)
	_boat(Vector3(163.0, 0.1, 56.0), 0.4)
	# Bollards along the quay.
	for i in range(12):
		solid.cylinder(Vector3(174.5, 0.55, -140.0 + i * 24.0), 0.22, 0.22, 0.7, Color(0.26, 0.26, 0.27), 8)
	# Crates near pump station dock.
	for i in range(5):
		solid.box(Vector3(166.0 + (i % 3) * 1.6, 0.5, 88.0 + (i / 3) * 1.6), Vector3(1.2, 1.0, 1.2), Color(0.45, 0.36, 0.25))

func _boat(pos: Vector3, rot: float) -> void:
	solid.box(pos + Vector3(0, 0.5, 0), Vector3(6.4, 0.8, 2.2), Color(0.56, 0.54, 0.5), rot)
	solid.box(pos + Vector3(0, 1.2, 0), Vector3(4.4, 0.6, 1.8), Color(0.2, 0.3, 0.38), rot)
	solid.box(pos + Vector3(-0.6, 2.0, 0), Vector3(1.8, 1.2, 1.4), Color(0.82, 0.8, 0.74), rot)
	solid.cylinder(pos + Vector3(1.8, 2.4, 0), 0.06, 0.05, 3.8, Color(0.4, 0.32, 0.24), 6)
	lamps.box(pos + Vector3(1.8, 4.2, 0), Vector3(0.16, 0.16, 0.16), Color(1, 1, 1))

# -------------------------- greenery & furniture --------------------------

func _tree(x: float, z: float, scale: float = 1.0) -> void:
	var trunk := Color(0.3, 0.23, 0.16)
	var leaf := Color(0.24, 0.36, 0.2) if rng.randf() < 0.5 else Color(0.3, 0.4, 0.22)
	solid.cylinder(Vector3(x, 1.4 * scale, z), 0.22 * scale, 0.16 * scale, 2.8 * scale, trunk, 7)
	solid.sphere_approx(Vector3(x, 3.6 * scale, z), 1.9 * scale, leaf, 4, 7)
	solid.sphere_approx(Vector3(x + 0.7 * scale, 2.9 * scale, z + 0.4 * scale), 1.3 * scale, leaf.lightened(0.06), 3, 6)
	colliders.append([Vector3(x, 1.4 * scale, z), Vector3(0.5, 2.8 * scale, 0.5)])

func _bench(x: float, z: float, rot: float = 0.0) -> void:
	var wood := Color(0.45, 0.33, 0.22)
	var iron := Color(0.2, 0.2, 0.22)
	solid.box(Vector3(x, 0.5, z), Vector3(1.9, 0.1, 0.55), wood, rot)
	solid.box(Vector3(x, 0.95, z - 0.26), Vector3(1.9, 0.5, 0.09), wood, rot)
	for sx in [-0.8, 0.8]:
		solid.box(Vector3(x + sx * cos(rot), 0.26, z - sx * sin(rot)), Vector3(0.1, 0.52, 0.5), iron, rot)

func _lamp_post(x: float, z: float, with_light: bool = false, rot: float = 0.0) -> void:
	solid.cylinder(Vector3(x, 2.6, z), 0.12, 0.09, 5.2, Color(0.19, 0.2, 0.22), 8)
	solid.box(Vector3(x + 0.55 * cos(rot), 5.15, z + 0.55 * sin(rot)), Vector3(1.3, 0.1, 0.1), Color(0.19, 0.2, 0.22), rot)
	lamps.box(Vector3(x + 1.1 * cos(rot), 4.98, z + 1.1 * sin(rot)), Vector3(0.46, 0.16, 0.3), Color(1, 1, 1), rot)
	if with_light:
		var l := OmniLight3D.new()
		l.position = Vector3(x + 1.1 * cos(rot), 4.8, z + 1.1 * sin(rot))
		l.omni_range = 14.0
		l.light_color = Color(1.0, 0.8, 0.52)
		l.light_energy = 0.2
		l.shadow_enabled = false
		city.add_child(l)
		lamp_lights.append(l)

func _build_greenery_and_streets() -> void:
	# Street trees along the main avenues (kept clear of doors and roads).
	var tree_spots := [
		[-150.0, 12.0], [-118.0, 12.0], [-70.0, 12.0], [-10.0, 12.0], [30.0, 12.0], [62.0, 12.0],
		[98.0, 12.0], [138.0, 12.0], [-150.0, -12.0], [-96.0, -12.0], [-40.0, -12.0], [22.0, -12.0], [58.0, -12.0],
		[-70.0, 78.0], [-40.0, 78.0], [20.0, 78.0], [52.0, 78.0], [100.0, 78.0], [130.0, 78.0],
		[-120.0, 78.0], [-150.0, 78.0], [-14.0, 58.0], [14.0, 58.0], [14.0, 118.0], [-14.0, 118.0],
		[-70.0, -78.0], [-36.0, -78.0], [34.0, -78.0], [64.0, -78.0], [104.0, -78.0], [140.0, -78.0],
		[74.0, 40.0], [74.0, -30.0], [-74.0, 40.0], [-74.0, -20.0], [74.0, 120.0], [-74.0, 120.0],
	]
	for s in tree_spots:
		if _on_road(float(s[0]), float(s[1]), 0.6) or _overlaps_any(float(s[0]) - 1.5, float(s[0]) + 1.5, float(s[1]) - 1.5, float(s[1]) + 1.5, 1.5):
			continue
		_tree(float(s[0]) + rng.randf_range(-0.8, 0.8), float(s[1]) + rng.randf_range(-0.8, 0.8), rng.randf_range(0.85, 1.25))
	# Pocket parks: benches and trees on green patches.
	var parks := [Vector3(-52.0, 0, 56.0), Vector3(46.0, 0, 58.0), Vector3(-24.0, 0, -72.0), Vector3(48.0, 0, -68.0)]
	for p in parks:
		solid.box(p + Vector3(0, 0.04, 0), Vector3(18.0, 0.12, 14.0), Color(0.25, 0.34, 0.21))
		_tree(p.x - 5.0, p.z - 3.0, 1.1)
		_tree(p.x + 5.0, p.z + 2.0, 0.95)
		_bench(p.x, p.z + 4.0, 0.0)
		_lamp_post(p.x - 7.0, p.z + 4.0, false, 0.0)
	# Benches and bins along the busiest sidewalks.
	_bench(-14.0, 10.0, PI)
	_bench(18.0, 10.0, PI)
	_bench(60.0, -10.0, 0.0)
	_bench(-62.0, 10.0, PI)
	for b in [[-20.0, 10.4], [24.0, 10.4], [56.0, -10.4], [-66.0, 10.4], [100.0, -26.0], [-34.0, 8.2]]:
		solid.cylinder(Vector3(float(b[0]), 0.45, float(b[1])), 0.28, 0.32, 0.9, Color(0.2, 0.24, 0.24), 9)
	# Crosswalk stripes near HQ and the cafe.
	for i in range(6):
		solid.box(Vector3(-3.0 + i * 1.2, 0.09, 6.8), Vector3(0.55, 0.02, 3.0), Color(0.8, 0.78, 0.7))
		solid.box(Vector3(-44.0 + i * 1.2, 0.09, 2.0), Vector3(0.55, 0.02, 3.0), Color(0.8, 0.78, 0.7))

func _build_street_lights() -> void:
	# Key lamps carry real omni lights; the rest are emissive heads batched above.
	var lit := [
		[15.0, 9.0, PI * 0.5], [-12.0, 9.0, PI * 0.5], [22.0, 9.0, PI * 0.5],
		[-40.0, 8.0, PI * 0.5], [-62.0, 9.0, PI * 0.5], [50.0, 9.0, PI * 0.5],
		[-6.0, -22.0, 0.0], [6.0, -58.0, PI], [6.0, 34.0, 0.0], [6.0, 68.0, 0.0],
		[-86.0, 62.0, PI * 0.5], [-128.0, 98.0, PI * 0.5], [97.0, 108.0, PI * 0.5],
		[82.0, -24.0, PI * 0.5], [140.0, 56.0, PI * 0.5], [-10.0, -110.0, PI * 0.5],
	]
	for l in lit:
		_lamp_post(float(l[0]), float(l[1]), true, float(l[2]))
	var more := [
		[-100.0, 12.0, PI * 0.5], [42.0, 12.0, PI * 0.5], [112.0, 12.0, PI * 0.5],
		[-10.0, 78.0, PI * 0.5], [42.0, 78.0, PI * 0.5], [112.0, 78.0, PI * 0.5],
		[-40.0, -78.0, PI * 0.5], [40.0, -78.0, PI * 0.5], [112.0, -24.0, PI * 0.5],
		[124.0, 108.0, PI * 0.5], [-118.0, 78.0, PI * 0.5], [80.0, 55.0, PI * 0.5],
		[-70.0, -12.0, PI], [6.0, -120.0, 0.0], [-50.0, 56.0, 0.0], [46.0, 58.0, 0.0],
	]
	for l in more:
		_lamp_post(float(l[0]), float(l[1]), false, float(l[2]))

func _build_surroundings() -> void:
	# Low stone wall around the old town edge on the west, plus scrub.
	for i in range(12):
		solid.box(Vector3(-172.0, 0.6, -150.0 + i * 28.0), Vector3(1.2, 1.2, 26.0), Color(0.38, 0.36, 0.32))
	# Scatter bushes outside the built area.
	for i in range(40):
		var x := rng.randf_range(-185.0, 170.0)
		var z := rng.randf_range(-200.0, 220.0)
		if x > 170.0 or (abs(x) < 172.0 and abs(z) < 172.0):
			continue
		solid.sphere_approx(Vector3(x, 0.5, z), rng.randf_range(0.8, 1.8), Color(0.22, 0.31, 0.19), 3, 6)
