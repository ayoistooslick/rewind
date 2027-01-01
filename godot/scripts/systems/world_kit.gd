extends RefCounted

## Geometry batching kit for Veyra. All static architecture is merged into a
## few vertex-coloured meshes per zone; shared materials are kept by reference
## so the day/night cycle can drive window emission and lamp brightness.

class Batch:
	var st: SurfaceTool
	var vertices := 0

	func _init() -> void:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(a)
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(b)
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(c)
		vertices += 3

	func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
		_tri(a, b, c, n, col)
		_tri(a, c, d, n, col)

	func box(center: Vector3, size: Vector3, col: Color, rot_y: float = 0.0, basis: Basis = Basis.IDENTITY) -> void:
		var b := basis
		if rot_y != 0.0:
			b = Basis(Vector3.UP, rot_y) * b
		box_xf(Transform3D(b, center), size, col)

	func box_xf(xf: Transform3D, size: Vector3, col: Color) -> void:
		var h := size * 0.5
		var p := [
			xf * Vector3(-h.x, -h.y, -h.z), xf * Vector3(h.x, -h.y, -h.z),
			xf * Vector3(h.x, h.y, -h.z), xf * Vector3(-h.x, h.y, -h.z),
			xf * Vector3(-h.x, -h.y, h.z), xf * Vector3(h.x, -h.y, h.z),
			xf * Vector3(h.x, h.y, h.z), xf * Vector3(-h.x, h.y, h.z),
		]
		var bx := xf.basis.x.normalized()
		var by := xf.basis.y.normalized()
		var bz := xf.basis.z.normalized()
		_quad(p[0], p[3], p[2], p[1], -bz, col) # front (-z)
		_quad(p[5], p[6], p[7], p[4], bz, col)  # back (+z)
		_quad(p[4], p[7], p[3], p[0], -bx, col) # left
		_quad(p[1], p[2], p[6], p[5], bx, col)  # right
		_quad(p[3], p[7], p[6], p[2], by, col)  # top
		_quad(p[0], p[1], p[5], p[4], -by, col) # bottom

	func cylinder(center: Vector3, r_bottom: float, r_top: float, height: float, col: Color, sides: int = 10, rot_y: float = 0.0) -> void:
		var h := height * 0.5
		for i in range(sides):
			var a0 := TAU * float(i) / float(sides) + rot_y
			var a1 := TAU * float(i + 1) / float(sides) + rot_y
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var b0 := center + d0 * r_bottom - Vector3(0, h, 0)
			var b1 := center + d1 * r_bottom - Vector3(0, h, 0)
			var t0 := center + d0 * r_top + Vector3(0, h, 0)
			var t1 := center + d1 * r_top + Vector3(0, h, 0)
			var n := (d0 + d1).normalized()
			_quad(b0, t0, t1, b1, n, col)
			if r_top > 0.001:
				_tri(center + Vector3(0, h, 0), t0, t1, Vector3.UP, col.lightened(0.06))
			_tri(center - Vector3(0, h, 0), b1, b0, Vector3.DOWN, col.darkened(0.12))

	func cone(center: Vector3, radius: float, height: float, col: Color, sides: int = 9) -> void:
		cylinder(center, radius, 0.01, height, col, sides)

	func sphere_approx(center: Vector3, radius: float, col: Color, rings: int = 4, segs: int = 8) -> void:
		for r in range(rings):
			var p0 := PI * float(r) / float(rings)
			var p1 := PI * float(r + 1) / float(rings)
			for s in range(segs):
				var t0 := TAU * float(s) / float(segs)
				var t1 := TAU * float(s + 1) / float(segs)
				var a := center + Vector3(sin(p0) * cos(t0), cos(p0), sin(p0) * sin(t0)) * radius
				var b := center + Vector3(sin(p0) * cos(t1), cos(p0), sin(p0) * sin(t1)) * radius
				var c := center + Vector3(sin(p1) * cos(t1), cos(p1), sin(p1) * sin(t1)) * radius
				var d := center + Vector3(sin(p1) * cos(t0), cos(p1), sin(p1) * sin(t0)) * radius
				var n := ((a + c) * 0.5 - center).normalized()
				_quad(a, b, c, d, n, col)

	func commit(parent: Node, material: Material, node_name: String = "Batch") -> MeshInstance3D:
		if vertices == 0:
			return null
		st.set_material(material)
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = mesh
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(mi)
		return mi

static func opaque_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "VeyraOpaque"
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.88
	m.metallic = 0.02
	m.metallic_specular = 0.35
	return m

static func glass_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "VeyraWindows"
	m.albedo_color = Color(0.17, 0.22, 0.28)
	m.roughness = 0.18
	m.metallic = 0.35
	m.emission_enabled = true
	m.emission = Color(1.0, 0.72, 0.38)
	m.emission_energy_multiplier = 0.0
	return m

static func lamp_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "VeyraLamps"
	m.albedo_color = Color(0.95, 0.85, 0.62)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.78, 0.45)
	m.emission_energy_multiplier = 0.4
	return m

static func water_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "VeyraWater"
	m.albedo_color = Color(0.09, 0.2, 0.26)
	m.roughness = 0.12
	m.metallic = 0.25
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.92
	return m

static func add_collider_boxes(parent: Node, boxes: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Collision"
	for entry in boxes:
		var c: Vector3 = entry[0]
		var s: Vector3 = entry[1]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s
		shape.shape = box
		shape.position = c
		body.add_child(shape)
	parent.add_child(body)
	return body

static func label(parent: Node, text: String, pos: Vector3, rot_y: float, size: float, color: Color, font_size: int = 64, pixel: float = 0.01) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = font_size
	l.pixel_size = pixel * size
	l.modulate = color
	l.outline_size = 0
	l.no_depth_test = false
	l.shaded = true
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	parent.add_child(l)
	return l
