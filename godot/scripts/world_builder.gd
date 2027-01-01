extends Node3D

## Assembles Veyra: environment, city, interiors, interactables, NPCs,
## vehicles and the day/night weather rig.

const WK = preload("res://scripts/systems/world_kit.gd")
const CityBuilder = preload("res://scripts/systems/city_builder.gd")
const InteriorsBuilder = preload("res://scripts/systems/interiors_builder.gd")
const Rig = preload("res://scripts/systems/character_rig.gd")
const NpcScript = preload("res://scripts/npc.gd")
const AmbientScript = preload("res://scripts/ambient_npc.gd")
const VehicleScript = preload("res://scripts/vehicle.gd")
const TrafficScript = preload("res://scripts/traffic_car.gd")

var opaque_mat: StandardMaterial3D
var glass_mat: StandardMaterial3D
var lamp_mat: StandardMaterial3D
var water_mat: StandardMaterial3D
var sun: DirectionalLight3D
var env_node: WorldEnvironment
var environment: Environment
var sky_mat: ProceduralSkyMaterial
var rain: CPUParticles3D
var city_root: Node3D
var interiors: Dictionary = {}
var interior_roots: Dictionary = {}
var spawns: Dictionary = {}
var interactables: Array = []
var markers: Dictionary = {}
var boards: Array = []
var lamp_lights: Array = []
var interior_lights: Array = []
var npcs: Array = []
var ambient_npcs: Array = []
var vehicles: Array = []
var traffic: Array = []
var currently_visible_zone := "city"
var road_segments_cache: Array = []
var rain_amount := 0.0

func build() -> void:
	_build_environment()
	opaque_mat = WK.opaque_material()
	glass_mat = WK.glass_material()
	lamp_mat = WK.lamp_material()
	water_mat = WK.water_material()
	var mats := {"opaque": opaque_mat, "glass": glass_mat, "lamp": lamp_mat, "water": water_mat}
	var cb = CityBuilder.new()
	var city_info: Dictionary = cb.build(self, mats)
	city_root = city_info["city"]
	lamp_lights = city_info["lamp_lights"]
	road_segments_cache = city_info["road_segments"]
	var ib = InteriorsBuilder.new()
	interiors = ib.build(self, mats, GameState.interior_origins)
	interior_roots = interiors["roots"]
	spawns = interiors["spawns"]
	interior_lights = interiors["lights"]
	_register_interactables()
	_build_markers()
	_build_npcs()
	_build_vehicles()
	_build_traffic()
	set_zone("city")
	update_time(GameState.time_minutes, true)

func _build_environment() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	add_child(sun)
	env_node = WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.42, 0.52)
	sky_mat.sky_horizon_color = Color(0.68, 0.66, 0.6)
	sky_mat.ground_bottom_color = Color(0.2, 0.22, 0.2)
	sky_mat.ground_horizon_color = Color(0.56, 0.54, 0.48)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.05
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.56, 0.6, 0.62)
	environment.fog_density = 0.0025
	environment.fog_sky_affect = 0.25
	env_node.environment = environment
	add_child(env_node)
	# Rain: follows the player in the game controller.
	rain = CPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 520
	rain.lifetime = 1.1
	rain.preprocess = 0.5
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(22, 1, 22)
	rain.direction = Vector3(0.12, -1, 0.06)
	rain.spread = 4.0
	rain.gravity = Vector3(0, -18, 0)
	rain.initial_velocity_min = 16.0
	rain.initial_velocity_max = 22.0
	rain.scale_amount_min = 0.4
	rain.scale_amount_max = 0.8
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.7)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.78, 0.84, 0.9, 0.42)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = rm
	rain.mesh = quad
	rain.emitting = false
	add_child(rain)

# ------------------------------ interactables ------------------------------

func _add_inspectables() -> void:
	for ins in interiors["inspects"]:
		var entry: Dictionary = ins.duplicate()
		entry["kind"] = "inspect"
		entry["label"] = str(ins.get("title", "Inspect"))
		entry["data"] = ins.duplicate()
		interactables.append(entry)
	for ex in interiors["exits"]:
		interactables.append({"id": "exit_" + str(ex["zone"]), "zone": ex["zone"], "pos": ex["pos"], "radius": ex["radius"], "label": ex["label"], "kind": "exit"})
	for b in interiors["boards"]:
		interactables.append({"id": "board", "zone": b["zone"], "pos": b["pos"], "radius": b["radius"], "label": "Examine evidence board", "kind": "board"})

func _register_interactables() -> void:
	_add_inspectables()
	# City inspectables (environmental storytelling).
	var city_inspects := [
		{"id": "city_memorial", "zone": "city", "pos": Vector3(86.5, 0.95, 109.6), "radius": 2.6, "title": "Memorial for Kayo", "subtitle": "Outside the Municipal Records Annex", "primary_kind": "examine", "evidence_id": "", "memory_id": "", "description": "A small, unofficial memorial on the grass beside the annex steps. Flowers of different ages, candles, a printed missing poster.", "collect_text": "Some flowers are two days old and browning at the edges. Others were left this morning. A child's note is pinned under a stone: 'Come home, K. — H.' A candle still smells of smoke. People out here are not waiting for a case number. They are waiting for her."},
		{"id": "city_intercom", "zone": "city", "pos": Vector3(-98.15, 1.55, 62.9), "radius": 2.4, "title": "Apartment intercom", "subtitle": "Hinazuki House · 14 Meridian Row", "primary_kind": "examine", "evidence_id": "", "memory_id": "", "description": "An old brass intercom panel beside the entrance. The names of residents have been rewritten so many times that the original labels are lost.", "collect_text": "Printed labels, corrected by hand in three different pens. 'HINAZUKI 4B' has been traced over twice. A strip of tape reads: 'bell broken — knock'. Someone has drawn a small star beside 4B."},
		{"id": "city_noticeboard", "zone": "city", "pos": Vector3(-90.8, 1.55, 61.2), "radius": 2.4, "title": "Residents' noticeboard", "subtitle": "Outside Hinazuki House", "primary_kind": "examine", "evidence_id": "", "memory_id": "", "description": "A wooden noticeboard crowded with overlapping community announcements. One of them mentions Kayo.", "collect_text": "Layers of paper, each one younger than the last. A missing cat. A lift repair cancelled twice. A community meeting about the harbour line. Under everything else, half-covered by a new event poster, a hand-written notice: 'CANDLELIGHT FOR KAYO — THURSDAY, 8PM, THE OLD PUMP.'"},
		{"id": "city_pump_yard", "zone": "city", "pos": Vector3(144.0, 1.5, 61.7), "radius": 2.6, "title": "Pump Station 9 yard", "subtitle": "Harbour line · restricted access", "primary_kind": "examine", "evidence_id": "", "memory_id": "m_pump_smell", "description": "A corrugated pump shed at the end of the harbour line. The yard smells of rust and diesel.", "collect_text": "Pump Station 9 smells of rust, diesel and wet wool. The lights still work. Somebody has been paying the power bill."},
	]
	for ci in city_inspects:
		var e: Dictionary = ci.duplicate()
		e["kind"] = "inspect"
		e["label"] = str(ci["title"])
		e["data"] = ci.duplicate()
		interactables.append(e)
	# Building doors from the story data.
	for place in GameState.places:
		var d: Dictionary = place.get("door", {})
		var pos := Vector3(float(d.get("x", 0)), 1.1, float(d.get("z", 0)))
		interactables.append({
			"id": "door_" + str(place["id"]), "zone": "city", "pos": pos, "radius": 3.2,
			"label": str(place.get("entranceLabel", "Enter")), "kind": "door", "place_id": str(place["id"]),
		})
	# Extra door graphics: small warm lamp above each doorway.
	var b: WK.Batch = WK.Batch.new()
	for place in GameState.places:
		var d: Dictionary = place.get("door", {})
		b.box(Vector3(float(d.get("x", 0)), 2.9, float(d.get("z", 0))), Vector3(0.6, 0.14, 0.24), Color(1, 1, 1))
	b.commit(city_root, lamp_mat, "DoorLamps")

func _build_markers() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.76, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.28)
	mat.emission_energy_multiplier = 1.4
	var mesh := SphereMesh.new()
	mesh.radius = 0.13
	mesh.height = 0.36
	mesh.radial_segments = 4
	mesh.rings = 2
	for it in interactables:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = (it["pos"] as Vector3) + Vector3(0, 1.55, 0)
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		markers[it["id"]] = mi

# ---------------------------------- NPCs ----------------------------------

func _build_npcs() -> void:
	var root := Node3D.new()
	root.name = "NPCs"
	add_child(root)
	for data in GameState.main_npcs:
		var npc := CharacterBody3D.new()
		npc.name = "NPC_" + str(data["id"])
		npc.set_script(NpcScript)
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.7
		col.shape = cap
		col.position = Vector3(0, 0.9, 0)
		npc.add_child(col)
		var rig := Node3D.new()
		rig.name = "Rig"
		rig.set_script(Rig)
		npc.add_child(rig)
		root.add_child(npc)
		var char_def: Dictionary = GameState.characters.get(str(data["id"]), {})
		npc.call("setup", str(data["id"]), data, char_def, rig)
		npcs.append(npc)
	for data in GameState.ambient_npcs:
		var npc := CharacterBody3D.new()
		npc.name = "Ambient_" + str(data["id"])
		npc.set_script(AmbientScript)
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.65
		col.shape = cap
		col.position = Vector3(0, 0.85, 0)
		npc.add_child(col)
		var rig := Node3D.new()
		rig.name = "Rig"
		rig.set_script(Rig)
		npc.add_child(rig)
		root.add_child(npc)
		npc.call("setup", data, rig, GameState.interior_origins)
		ambient_npcs.append(npc)

# -------------------------------- vehicles --------------------------------

func make_car_visual(kind: String, color: Color) -> Node3D:
	var root := Node3D.new()
	var solid := WK.Batch.new()
	var glass := WK.Batch.new()
	var lamps := WK.Batch.new()
	var length := 4.4
	var width := 1.9
	var body_h := 0.62
	if kind == "hatchback":
		length = 3.9
	elif kind == "police":
		length = 4.7
	solid.box(Vector3(0, 0.62, 0), Vector3(width, body_h, length), color)
	solid.box(Vector3(0, 0.95, 0), Vector3(width - 0.16, 0.24, length - 0.5), color.darkened(0.08))
	var cabin_len := length * 0.52
	var cabin_z := -0.15 if kind == "hatchback" else 0.05
	solid.box(Vector3(0, 1.22, cabin_z), Vector3(width - 0.26, 0.5, cabin_len), color.darkened(0.12))
	glass.box(Vector3(0, 1.24, cabin_z - cabin_len * 0.5 - 0.03), Vector3(width - 0.44, 0.36, 0.08), Color(1, 1, 1))
	glass.box(Vector3(0, 1.24, cabin_z + cabin_len * 0.5 + 0.03), Vector3(width - 0.44, 0.36, 0.08), Color(1, 1, 1))
	glass.box(Vector3(-width * 0.5 + 0.14, 1.24, cabin_z), Vector3(0.08, 0.34, cabin_len - 0.3), Color(1, 1, 1))
	glass.box(Vector3(width * 0.5 - 0.14, 1.24, cabin_z), Vector3(0.08, 0.34, cabin_len - 0.3), Color(1, 1, 1))
	for wx in [-width * 0.5 + 0.16, width * 0.5 - 0.16]:
		for wz in [-length * 0.32, length * 0.32]:
			solid.cylinder(Vector3(wx, 0.34, wz), 0.34, 0.34, 0.24, Color(0.1, 0.1, 0.11), 12, 0.0)
			solid.cylinder(Vector3(wx, 0.34, wz), 0.18, 0.18, 0.26, Color(0.5, 0.5, 0.52), 10, 0.0)
	lamps.box(Vector3(-0.62, 0.66, -length * 0.5 - 0.01), Vector3(0.34, 0.16, 0.06), Color(1, 1, 1))
	lamps.box(Vector3(0.62, 0.66, -length * 0.5 - 0.01), Vector3(0.34, 0.16, 0.06), Color(1, 1, 1))
	solid.box(Vector3(-0.62, 0.68, length * 0.5 + 0.01), Vector3(0.36, 0.14, 0.05), Color(0.6, 0.16, 0.14))
	solid.box(Vector3(0.62, 0.68, length * 0.5 + 0.01), Vector3(0.36, 0.14, 0.05), Color(0.6, 0.16, 0.14))
	if kind == "police":
		solid.box(Vector3(0, 1.56, cabin_z), Vector3(1.2, 0.14, 0.3), Color(0.9, 0.9, 0.92))
		lamps.box(Vector3(-0.36, 1.66, cabin_z), Vector3(0.42, 0.14, 0.26), Color(0.35, 0.55, 1.0))
		lamps.box(Vector3(0.36, 1.66, cabin_z), Vector3(0.42, 0.14, 0.26), Color(1.0, 0.3, 0.25))
		solid.box(Vector3(0, 0.9, -0.4), Vector3(width + 0.02, 0.3, 1.5), Color(0.92, 0.92, 0.9))
	solid.box(Vector3(-width * 0.5 - 0.08, 1.16, cabin_z - cabin_len * 0.3), Vector3(0.16, 0.1, 0.22), color.darkened(0.3))
	solid.box(Vector3(width * 0.5 + 0.08, 1.16, cabin_z - cabin_len * 0.3), Vector3(0.16, 0.1, 0.22), color.darkened(0.3))
	solid.commit(root, opaque_mat, "Body")
	glass.commit(root, glass_mat, "Glass")
	lamps.commit(root, lamp_mat, "Lights")
	return root

func _build_vehicles() -> void:
	var defs := [
		{"id": "police_cruiser", "name": "Veyra PD Cruiser", "kind": "police", "x": 12.0, "z": -8.2, "heading": PI * 0.5, "color": Color(0.88, 0.88, 0.86)},
		{"id": "grey_sedan", "name": "Grey Sedan", "kind": "sedan", "x": 27.0, "z": -8.2, "heading": PI * 0.5, "color": Color(0.42, 0.44, 0.47)},
		{"id": "blue_sedan", "name": "Blue Sedan", "kind": "sedan", "x": 49.0, "z": -8.2, "heading": PI * 0.5, "color": Color(0.24, 0.34, 0.45)},
		{"id": "rust_hatch", "name": "Rusty Hatchback", "kind": "hatchback", "x": -42.0, "z": -8.2, "heading": PI * 0.5, "color": Color(0.54, 0.35, 0.24)},
		{"id": "white_hatch", "name": "White Hatchback", "kind": "hatchback", "x": -64.0, "z": 8.2, "heading": -PI * 0.5, "color": Color(0.76, 0.75, 0.7)},
		{"id": "station_sedan", "name": "Station Wagon", "kind": "sedan", "x": 140.0, "z": 55.6, "heading": 0.0, "color": Color(0.36, 0.42, 0.36)},
	]
	for d in defs:
		var car := VehicleBody3D.new()
		car.name = "Car_" + str(d["id"])
		car.set_script(VehicleScript)
		var visual := make_car_visual(str(d["kind"]), d["color"])
		visual.name = "Visual"
		car.add_child(visual)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.9, 1.2, 4.4)
		col.shape = shape
		col.position = Vector3(0, 0.95, 0)
		car.add_child(col)
		for wp in [Vector3(-0.86, 0.34, -1.4), Vector3(0.86, 0.34, -1.4), Vector3(-0.86, 0.34, 1.4), Vector3(0.86, 0.34, 1.4)]:
			var wheel := VehicleWheel3D.new()
			wheel.position = wp
			wheel.wheel_radius = 0.34
			wheel.wheel_rest_length = 0.12
			wheel.suspension_travel = 0.2
			wheel.use_as_traction = true
			wheel.use_as_steering = wp.z < 0
			car.add_child(wheel)
		var cam := Camera3D.new()
		cam.name = "CarCam"
		cam.position = Vector3(0, 3.4, 7.2)
		cam.rotation_degrees = Vector3(-18, 0, 0)
		cam.fov = 68.0
		cam.current = false
		car.add_child(cam)
		car.position = Vector3(float(d["x"]), 0.15, float(d["z"]))
		car.rotation.y = float(d["heading"])
		car.call("setup", str(d["id"]), str(d["name"]))
		add_child(car)
		vehicles.append(car)

func _build_traffic() -> void:
	var routes := [
		{"from": Vector3(-165, 0.1, -2.9), "to": Vector3(165, 0.1, -2.9), "speed": 9.5, "kind": "sedan", "color": Color(0.5, 0.2, 0.18)},
		{"from": Vector3(165, 0.1, 2.9), "to": Vector3(-165, 0.1, 2.9), "speed": 8.5, "kind": "hatchback", "color": Color(0.3, 0.38, 0.42)},
		{"from": Vector3(-74, 0.1, -87.5), "to": Vector3(168, 0.1, -87.5), "speed": 10.0, "kind": "sedan", "color": Color(0.62, 0.58, 0.48)},
		{"from": Vector3(168, 0.1, -92.5), "to": Vector3(-74, 0.1, -92.5), "speed": 9.0, "kind": "hatchback", "color": Color(0.3, 0.3, 0.33)},
		{"from": Vector3(81.4, 0.1, -165), "to": Vector3(81.4, 0.1, 160), "speed": 9.0, "kind": "sedan", "color": Color(0.2, 0.28, 0.4)},
		{"from": Vector3(86.6, 0.1, 160), "to": Vector3(86.6, 0.1, -165), "speed": 8.0, "kind": "police", "color": Color(0.85, 0.85, 0.82)},
		{"from": Vector3(-165, 0.1, 87.2), "to": Vector3(165, 0.1, 87.2), "speed": 9.2, "kind": "hatchback", "color": Color(0.46, 0.32, 0.24)},
		{"from": Vector3(165, 0.1, 92.8), "to": Vector3(-165, 0.1, 92.8), "speed": 8.6, "kind": "sedan", "color": Color(0.4, 0.42, 0.4)},
	]
	for r in routes:
		var car := Node3D.new()
		car.set_script(TrafficScript)
		var visual := make_car_visual(str(r["kind"]), r["color"])
		car.add_child(visual)
		add_child(car)
		car.call("setup", r["from"], r["to"], float(r["speed"]))
		traffic.append(car)

# ----------------------------- zones and time -----------------------------

func set_zone(zone: String) -> void:
	currently_visible_zone = zone
	if city_root:
		city_root.visible = zone == "city"
	if rain:
		rain.visible = zone == "city"
	for id in interior_roots.keys():
		(interior_roots[id] as Node3D).visible = (id == zone)
	for npc in npcs:
		npc.call("set_active_zone", zone)
	for amb in ambient_npcs:
		amb.call("set_active_zone", zone)
	for v in vehicles:
		(v as Node3D).visible = zone == "city"
	for t in traffic:
		(t as Node3D).visible = zone == "city"

func update_time(minutes: float, force: bool = false) -> void:
	var m := fposmod(minutes - 480.0, 1440.0) / 1440.0  # 0 at 08:00
	var day := 0.0
	# Sun arc: day 0.0-0.45, dusk 0.45-0.6, night 0.6-1.0.
	var elev := 0.0
	if m < 0.45:
		elev = lerp(0.35, 1.0, sin(m / 0.45 * PI))
	elif m < 0.58:
		elev = lerp(1.0, 0.0, (m - 0.45) / 0.13)
	else:
		elev = 0.0
	var day_factor: float = clamp(elev, 0.0, 1.0)
	if m < 0.45:
		day = 1.0
	else:
		day = clamp(1.0 - (m - 0.45) / 0.16, 0.0, 1.0)
	if sun:
		sun.light_energy = lerp(0.12, 1.3, day_factor)
		sun.light_color = Color(1.0, 0.9, 0.76).lerp(Color(1.0, 0.72, 0.5), clamp((m - 0.35) / 0.15, 0.0, 1.0)) if m < 0.58 else Color(0.62, 0.7, 0.86)
		var sun_angle := -PI * 0.5 + m * TAU
		sun.rotation = Vector3(-lerp(0.15, 1.05, day_factor), rad_to_deg(0.0) + m * 360.0, 0.0)
		sun.rotation_degrees = Vector3(-lerp(12.0, 64.0, day_factor), 32.0 + m * 120.0, 0.0)
	if environment:
		environment.ambient_light_energy = lerp(0.22, 0.95, day_factor)
		var night_top := Color(0.04, 0.07, 0.13)
		var night_hor := Color(0.12, 0.15, 0.21)
		var day_top := Color(0.32, 0.44, 0.56)
		var day_hor := Color(0.72, 0.7, 0.64)
		var dusk_top := Color(0.28, 0.24, 0.36)
		var dusk_hor := Color(0.78, 0.5, 0.36)
		var r := rain_amount
		var top_c: Color
		var hor_c: Color
		if m < 0.45:
			top_c = day_top.lerp(dusk_top, clamp((m - 0.3) / 0.15, 0.0, 1.0))
			hor_c = day_hor.lerp(dusk_hor, clamp((m - 0.3) / 0.15, 0.0, 1.0))
		elif m < 0.6:
			top_c = dusk_top.lerp(night_top, (m - 0.45) / 0.15)
			hor_c = dusk_hor.lerp(night_hor, (m - 0.45) / 0.15)
		else:
			top_c = night_top
			hor_c = night_hor
		# Rain drains colour out of the sky.
		top_c = top_c.lerp(top_c.lerp(Color(0.3, 0.32, 0.34), 0.5), r * 0.5)
		hor_c = hor_c.lerp(hor_c.lerp(Color(0.48, 0.5, 0.5), 0.5), r * 0.5)
		if sky_mat:
			sky_mat.sky_top_color = top_c
			sky_mat.sky_horizon_color = hor_c
			sky_mat.ground_horizon_color = hor_c.darkened(0.2)
		environment.fog_light_color = hor_c.darkened(0.15)
		environment.fog_density = lerp(0.002, 0.007, r) + (1.0 - day_factor) * 0.002
	var night := 1.0 - day_factor
	if glass_mat:
		glass_mat.emission_energy_multiplier = night * 1.35
	if lamp_mat:
		lamp_mat.emission_energy_multiplier = 0.35 + night * 2.2
	for l in lamp_lights:
		(l as Light3D).light_energy = 0.15 + night * 1.5
		(l as Light3D).visible = night > 0.05
	if rain:
		rain.emitting = rain_amount > 0.05 and currently_visible_zone == "city"
		rain.amount = int(lerp(180, 620, clamp(rain_amount, 0.0, 1.0)))

func set_rain(amount: float) -> void:
	rain_amount = clamp(amount, 0.0, 1.0)
	update_time(GameState.time_minutes)

func update_markers(zone: String, pulse_t: float) -> void:
	for it in interactables:
		var mi: MeshInstance3D = markers.get(it["id"], null)
		if mi == null:
			continue
		var show := str(it.get("zone", "")) == zone
		if show and str(it.get("kind", "")) == "inspect":
			var data: Dictionary = it.get("data", {})
			var ev_id := str(data.get("evidence_id", ""))
			var mem_id := str(data.get("memory_id", ""))
			if ev_id != "" and GameState.evidence.has(ev_id) and bool(GameState.evidence[ev_id].discovered):
				show = false
			elif ev_id == "" and mem_id != "" and GameState.archive_memory.has(mem_id):
				show = false
		mi.visible = show
		if show:
			mi.position.y = (it["pos"] as Vector3).y + 1.55 + sin(pulse_t * 2.4 + float(it["id"].hash() % 7)) * 0.08
			mi.rotation.y = pulse_t * 1.4
