class_name HazoItemModels
extends RefCounted

const _TOON := preload("res://shaders/toon_prop.gdshader")

static func build(parts: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for p in parts:
		var prim := _primitive(p)
		if prim == null:
			continue
		var t := Transform3D(Basis.from_euler(_deg(p.get("rot", Vector3.ZERO))),
				p.get("at", Vector3.ZERO))
		var st := SurfaceTool.new()
		st.append_from(prim, 0, t)
		st.set_material(material(p.get("color", Color.WHITE), float(p.get("emit", 0.0))))
		st.commit(out)
	return out

static func _deg(v: Vector3) -> Vector3:
	return Vector3(deg_to_rad(v.x), deg_to_rad(v.y), deg_to_rad(v.z))

static func _primitive(p: Dictionary) -> PrimitiveMesh:
	match str(p.get("shape", "box")):
		"box":
			var b := BoxMesh.new()
			b.size = p.get("size", Vector3.ONE * 0.1)
			return b
		"cyl":
			var c := CylinderMesh.new()
			c.top_radius = float(p.get("r", 0.05))
			c.bottom_radius = float(p.get("r2", c.top_radius))
			c.height = float(p.get("h", 0.3))
			c.radial_segments = 10
			c.rings = 1
			return c
		"crystal":
			var c := CylinderMesh.new()
			c.top_radius = float(p.get("r", 0.03)) * 0.15
			c.bottom_radius = float(p.get("r", 0.03))
			c.height = float(p.get("h", 0.12))
			c.radial_segments = 6
			c.rings = 1
			return c
		"blade":
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = float(p.get("r", 0.04))
			c.height = float(p.get("h", 0.12))
			c.radial_segments = 4
			c.rings = 1
			return c
		"ball":
			var s := SphereMesh.new()
			s.radius = float(p.get("r", 0.03))
			s.height = s.radius * 2.0
			s.radial_segments = 8
			s.rings = 5
			return s
		"ring":
			var t := TorusMesh.new()
			var r := float(p.get("r", 0.05))
			var tube := float(p.get("t", 0.01))
			t.inner_radius = r - tube
			t.outer_radius = r + tube
			t.rings = 12
			t.ring_segments = 6
			return t
	return null

static var _mats := {}

static func material(color: Color, emit: float = 0.0) -> Material:
	var key := "%s|%.2f" % [color, emit]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = _TOON
	m.set_shader_parameter("albedo_color", color)
	if emit > 0.0:
		m.set_shader_parameter("brightness", 1.0 + emit * 1.6)
	HazoPackImport.outline(m)
	_mats[key] = m
	return m
