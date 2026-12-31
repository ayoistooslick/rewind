extends Node3D

const DISTRICT_SIZE := 90.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 12345
	build()

func build() -> void:
	build_environment()
	build_districts()
	build_roads()
	build_landmarks()
	build_interiors()
	build_evidence()
	build_vehicles()
	build_npcs()
	build_lights()

func mat(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func box(parent: Node, pos: Vector3, size: Vector3, color: Color, name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = pos
	if name != "":
		mi.name = name
	parent.add_child(mi)
	# collision
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.position = pos
	body.add_child(col)
	parent.add_child(body)
	return mi

func cylinder(parent: Node, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi

func build_environment() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	ground.material_override = mat(Color(0.25, 0.32, 0.22), 0.95)
	ground.position = Vector3(0, -0.05, 0)
	add_child(ground)
	# water
	var water := MeshInstance3D.new()
	var wplane := PlaneMesh.new()
	wplane.size = Vector2(120, 400)
	water.mesh = wplane
	water.material_override = mat(Color(0.12, 0.25, 0.35), 0.3)
	water.position = Vector3(170, -0.1, 0)
	add_child(water)

func build_districts() -> void:
	var centers := {
		"central": Vector3(0, 0, 0),
		"records": Vector3(-100, 0, 0),
		"residential": Vector3(0, 0, 100),
		"transit": Vector3(100, 0, 0),
		"industrial": Vector3(0, 0, -100),
	}
	for name in centers.keys():
		var c: Vector3 = centers[name]
		var col := Color(0.45, 0.42, 0.38)
		match name:
			"records": col = Color(0.38, 0.40, 0.44)
			"residential": col = Color(0.50, 0.45, 0.38)
			"transit": col = Color(0.40, 0.42, 0.40)
			"industrial": col = Color(0.35, 0.34, 0.32)
			"central": col = Color(0.55, 0.50, 0.42)
		var plate := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(DISTRICT_SIZE, DISTRICT_SIZE)
		plate.mesh = pm
		plate.material_override = mat(col, 0.9)
		plate.position = c + Vector3(0, 0.01, 0)
		add_child(plate)
		# buildings
		for i in range(18):
			var x := c.x + rng.randf_range(-35, 35)
			var z := c.z + rng.randf_range(-35, 35)
			if Vector2(x - c.x, z - c.z).length() < 8:
				continue
			var w := rng.randf_range(6, 14)
			var d := rng.randf_range(6, 14)
			var h := rng.randf_range(4, 16)
			var color := col.lightened(rng.randf_range(-0.1, 0.15))
			box(add_child_node("Buildings"), Vector3(x, h/2, z), Vector3(w, h, d), color)

func add_child_node(name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	add_child(n)
	return n

func build_roads() -> void:
	var roads := Node3D.new()
	roads.name = "Roads"
	add_child(roads)
	# cross
	var r1 := box(roads, Vector3(0, 0.02, 0), Vector3(360, 0.05, 14), Color(0.2, 0.2, 0.22))
	var r2 := box(roads, Vector3(0, 0.02, 0), Vector3(14, 0.05, 360), Color(0.2, 0.2, 0.22))
	# district connectors already cross
	# sidewalks
	box(roads, Vector3(0, 0.06, 7.5), Vector3(360, 0.1, 1), Color(0.5, 0.5, 0.48))
	box(roads, Vector3(0, 0.06, -7.5), Vector3(360, 0.1, 1), Color(0.5, 0.5, 0.48))

func build_landmarks() -> void:
	var lm := Node3D.new()
	lm.name = "Landmarks"
	add_child(lm)
	# police station central-east
	box(lm, Vector3(25, 4, 25), Vector3(24, 8, 18), Color(0.45, 0.48, 0.52))
	box(lm, Vector3(25, 9, 25), Vector3(26, 1, 20), Color(0.3, 0.32, 0.35))
	# archive records
	box(lm, Vector3(-100, 5, 0), Vector3(30, 10, 22), Color(0.42, 0.44, 0.48))
	# transit control
	box(lm, Vector3(100, 4, 0), Vector3(26, 8, 20), Color(0.4, 0.44, 0.42))
	# industrial pump station
	cylinder(lm, Vector3(0, 3, -100), 6, 6, Color(0.35, 0.36, 0.34))
	# residential apartments
	for i in range(3):
		box(lm, Vector3(-8 + i*12, 6, 100), Vector3(10, 12, 10), Color(0.55, 0.5, 0.45))

func build_interiors() -> void:
	var ints := Node3D.new()
	ints.name = "Interiors"
	add_child(ints)
	# Records Annex interior
	var annex := Node3D.new()
	annex.name = "RecordsAnnex"
	annex.position = Vector3(-100, 0, 20)
	ints.add_child(annex)
	# floor
	var floor := MeshInstance3D.new()
	var fp := PlaneMesh.new()
	fp.size = Vector2(16, 12)
	floor.mesh = fp
	floor.material_override = mat(Color(0.6, 0.55, 0.48))
	floor.position = Vector3(0, 0.01, 0)
	annex.add_child(floor)
	# walls
	box(annex, Vector3(0, 1.5, -6), Vector3(16, 3, 0.3), Color(0.7, 0.68, 0.62))
	box(annex, Vector3(0, 1.5, 6), Vector3(16, 3, 0.3), Color(0.7, 0.68, 0.62))
	box(annex, Vector3(-8, 1.5, 0), Vector3(0.3, 3, 12), Color(0.7, 0.68, 0.62))
	box(annex, Vector3(8, 1.5, 0), Vector3(0.3, 3, 12), Color(0.7, 0.68, 0.62))
	# desk
	box(annex, Vector3(-2, 0.5, 0), Vector3(4, 1, 2), Color(0.45, 0.35, 0.25))
	# Kayo apartment
	var apt := Node3D.new()
	apt.name = "KayoApartment"
	apt.position = Vector3(0, 0, 115)
	ints.add_child(apt)
	var af := MeshInstance3D.new()
	var ap := PlaneMesh.new()
	ap.size = Vector2(12, 10)
	af.mesh = ap
	af.material_override = mat(Color(0.62, 0.58, 0.52))
	af.position = Vector3(0, 0.01, 0)
	apt.add_child(af)
	box(apt, Vector3(0, 1.5, -5), Vector3(12, 3, 0.3), Color(0.72, 0.7, 0.66))
	box(apt, Vector3(0, 1.5, 5), Vector3(12, 3, 0.3), Color(0.72, 0.7, 0.66))
	box(apt, Vector3(-6, 1.5, 0), Vector3(0.3, 3, 10), Color(0.72, 0.7, 0.66))
	box(apt, Vector3(6, 1.5, 0), Vector3(0.3, 3, 10), Color(0.72, 0.7, 0.66))
	box(apt, Vector3(0, 0.4, 2), Vector3(3, 0.8, 2), Color(0.5, 0.4, 0.3))

func build_evidence() -> void:
	var evs := Node3D.new()
	evs.name = "Evidence"
	add_child(evs)
	var items := [
		{"id":"access_log","pos":Vector3(-100,1,22),"title":"Annex Register"},
		{"id":"archive_request","pos":Vector3(-100,1,18),"title":"Sealed File Request"},
		{"id":"harborlight_receipt","pos":Vector3(-95,1,20),"title":"Harborlight Receipt"},
		{"id":"kayo_calendar","pos":Vector3(2,1,115),"title":"Kayo Calendar"},
		{"id":"kayo_diary","pos":Vector3(-2,1,117),"title":"Kayo Diary"},
		{"id":"van_photo","pos":Vector3(5,1,5),"title":"Transit Photo"},
		{"id":"van_signout","pos":Vector3(100,1,5),"title":"Van Sign-out"},
		{"id":"transit_garage_log","pos":Vector3(100,1,-5),"title":"Garage Log"},
		{"id":"cctv_request","pos":Vector3(95,1,0),"title":"CCTV Request"},
		{"id":"pump_station_photo","pos":Vector3(8,1,-95),"title":"Pump Photo"},
		{"id":"pump_holding_evidence","pos":Vector3(0,1,-100),"title":"Pump Holding"},
		{"id":"sachiko_statement","pos":Vector3(-4,1,113),"title":"Sachiko Statement"},
		{"id":"harborlight_clipping","pos":Vector3(-6,1,111),"title":"Clipping"},
		{"id":"hiromi_statement","pos":Vector3(40,1,40),"title":"Hiromi Statement"},
		{"id":"triage_record","pos":Vector3(45,1,38),"title":"Triage Record"},
		{"id":"airi_statement","pos":Vector3(10,1,10),"title":"Airi Statement"},
	]
	for it in items:
		var area := Area3D.new()
		area.name = "Evidence_" + it.id
		area.position = it.pos
		var col := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 1.2
		col.shape = shape
		area.add_child(col)
		var mesh := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.35
		mesh.mesh = sm
		mesh.material_override = mat(Color(0.9, 0.75, 0.2), 0.4)
		area.add_child(mesh)
		area.set_meta("evidence_id", it.id)
		area.set_script(load("res://scripts/evidence_item.gd"))
		evs.add_child(area)

func build_vehicles() -> void:
	var vs := Node3D.new()
	vs.name = "Vehicles"
	add_child(vs)
	var models := ["sedan.glb","taxi.glb","hatchback.glb"]
	var positions := [Vector3(15,0,15), Vector3(-15,0,-15), Vector3(30,0,-30)]
	for i in range(models.size()):
		var vb := VehicleBody3D.new()
		vb.name = "Vehicle%d" % i
		vb.position = positions[i]
		var scene := load("res://assets/models/" + models[i]) as PackedScene
		if scene:
			var m = scene.instantiate()
			vb.add_child(m)
		# collision body approx
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2,1,4)
		col.shape = shape
		col.position = Vector3(0,0.5,0)
		vb.add_child(col)
		# wheels
		for wpos in [Vector3(-0.8,0,1.2), Vector3(0.8,0,1.2), Vector3(-0.8,0,-1.2), Vector3(0.8,0,-1.2)]:
			var wheel := VehicleWheel3D.new()
			wheel.position = wpos
			wheel.use_as_traction = true
			wheel.use_as_steering = (wpos.z > 0)
			vb.add_child(wheel)
		vb.set_script(load("res://scripts/vehicle.gd"))
		vs.add_child(vb)

func build_npcs() -> void:
	var ns := Node3D.new()
	ns.name = "NPCs"
	add_child(ns)
	var main_ids := ["gaku","kayo","kenya","airi","hiromi","sachiko","jun","satoru"]
	var model_files := ["Smooth_Male_Suit.glb","Smooth_Female_Dress.glb","Smooth_Male_Casual.glb","Smooth_Female_TankTop.glb","Smooth_Female_Alternative.glb","Smooth_Female_Casual.glb","Smooth_Male_LongSleeve.glb","Smooth_Male_Shirt.glb"]
	for i in range(main_ids.size()):
		var body := CharacterBody3D.new()
		body.name = main_ids[i]
		body.position = Vector3(i*2, 0, 0)
		var scene := load("res://assets/models/" + model_files[i]) as PackedScene
		if scene:
			var m = scene.instantiate()
			body.add_child(m)
		var col := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.35
		shape.height = 1.7
		col.shape = shape
		col.position = Vector3(0,0.85,0)
		body.add_child(col)
		body.set_script(load("res://scripts/npc.gd"))
		# schedule from data
		var npc_data := {}
		for n in GameState.main_npcs:
			if n.id == main_ids[i]:
				npc_data = n
		body.call("setup", main_ids[i], npc_data)
		ns.add_child(body)
	# ambient npcs
	for i in range(12):
		var ab := CharacterBody3D.new()
		ab.name = "Ambient%d" % i
		ab.position = Vector3(rng.randf_range(-120,120),0,rng.randf_range(-120,120))
		var scene := load("res://assets/models/Smooth_Male_Casual.glb") as PackedScene
		if scene and i % 2 == 0:
			scene = load("res://assets/models/Smooth_Female_Casual.glb") as PackedScene
		if scene:
			var m = scene.instantiate()
			m.scale = Vector3(0.95,0.95,0.95)
			ab.add_child(m)
		var col := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.3
		shape.height = 1.6
		col.shape = shape
		col.position = Vector3(0,0.8,0)
		ab.add_child(col)
		ns.add_child(ab)

func build_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)