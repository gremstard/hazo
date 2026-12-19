class_name HazoPackImport
extends RefCounted

static func fix_materials(mesh: Mesh) -> Mesh:
	if mesh == null:
		return null
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s),
				mesh.surface_get_arrays(s))
		var src := mesh.surface_get_material(s)
		if src is StandardMaterial3D:
			var m: StandardMaterial3D = (src as StandardMaterial3D).duplicate()
			m.albedo_color = m.albedo_color.linear_to_srgb()
			out.surface_set_material(s, m)
		elif src != null:
			out.surface_set_material(s, src)
	return out

static func gamma_error(mesh: Mesh) -> float:
	if mesh == null:
		return 0.0
	var worst := 0.0
	for s in mesh.get_surface_count():
		var src := mesh.surface_get_material(s)
		if not (src is StandardMaterial3D):
			continue
		var a: Color = (src as StandardMaterial3D).albedo_color
		var b: Color = a.linear_to_srgb()
		worst = maxf(worst, absf(b.r - a.r))
		worst = maxf(worst, absf(b.g - a.g))
		worst = maxf(worst, absf(b.b - a.b))
	return worst

const TOON := "res://shaders/toon_prop.gdshader"
const TOON_2SIDED := "res://shaders/toon_prop_2sided.gdshader"
const TOON_CUTOUT := "res://shaders/toon_prop_cutout.gdshader"
const OUTLINE := "res://shaders/toon_outline.gdshader"
static var _outline_mat: ShaderMaterial
const SMOOTH_ANGLE_DEG := 80.0

static func prepare(mesh: Mesh, force_double_sided := false, linear_kd := true) -> Mesh:
	var m := fix_materials(mesh) if linear_kd else _copy_mesh(mesh)
	return toonify(smooth_normals(merge_surfaces(m)), force_double_sided)

static func merge_surfaces(mesh: Mesh) -> Mesh:
	if mesh == null or mesh.get_surface_count() <= 1:
		return mesh
	var groups := {}
	var order: Array = []
	for s in mesh.get_surface_count():
		var key := _material_key(mesh.surface_get_material(s))
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		groups[key].append(s)
	if order.size() == mesh.get_surface_count():
		return mesh
	var out := ArrayMesh.new()
	for key in order:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s in groups[key]:
			st.append_from(mesh, s, Transform3D.IDENTITY)
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1,
				mesh.surface_get_material(groups[key][0]))
	return out

static func _material_key(m: Material) -> String:
	if m == null:
		return "<none>"
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return "%s|%s|%s|%d|%d" % [b.resource_name, b.albedo_color,
				b.albedo_texture.resource_path if b.albedo_texture else "",
				b.cull_mode, b.transparency]
	return str(m.get_instance_id())

static func _copy_mesh(mesh: Mesh) -> Mesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s),
				mesh.surface_get_arrays(s))
		var src := mesh.surface_get_material(s)
		out.surface_set_material(s, src.duplicate() if src != null else null)
	return out

static func smooth_normals(mesh: Mesh, angle := SMOOTH_ANGLE_DEG, across := false) -> Mesh:
	if mesh == null:
		return null
	var cos_limit := cos(deg_to_rad(angle)) - 0.0001
	var out := ArrayMesh.new()
	var am := mesh as ArrayMesh
	if am != null:
		out.blend_shape_mode = am.blend_shape_mode
		for b in am.get_blend_shape_count():
			out.add_blend_shape(am.get_blend_shape_name(b))
	var shared := {}
	if across:
		for s in mesh.get_surface_count():
			_face_normals(mesh.surface_get_arrays(s), shared)
	for s in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var blends: Array = mesh.surface_get_blend_shape_arrays(s)
		var flags: int = mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals = arrays[Mesh.ARRAY_NORMAL]
		if normals == null or (normals as PackedVector3Array).size() != verts.size():
			out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arrays, blends, {}, flags)
			out.surface_set_material(s, mesh.surface_get_material(s))
			continue
		var orig: PackedVector3Array = normals
		var around := shared
		if not across:
			around = {}
			_face_normals(arrays, around)

		var smooth := PackedVector3Array()
		smooth.resize(verts.size())
		for v in verts.size():
			var own: Vector3 = orig[v].normalized()
			var key := Vector3i((verts[v] * 4096.0).round())
			var sum := Vector3.ZERO
			for fn in around.get(key, []):
				if (fn as Vector3).normalized().dot(own) >= cos_limit:
					sum += fn
			smooth[v] = sum.normalized() if sum.length_squared() > 1e-14 else own
		arrays[Mesh.ARRAY_NORMAL] = smooth
		arrays[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arrays, blends, {}, flags)
		out.surface_set_material(s, mesh.surface_get_material(s))
	return out

static func _face_normals(arrays: Array, around: Dictionary) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals = arrays[Mesh.ARRAY_NORMAL]
	if normals == null or (normals as PackedVector3Array).size() != verts.size():
		return
	var orig: PackedVector3Array = normals
	var idx = arrays[Mesh.ARRAY_INDEX]
	var index: PackedInt32Array
	if idx == null or (idx as PackedInt32Array).is_empty():
		index = PackedInt32Array(range(verts.size()))
	else:
		index = idx
	for i in range(0, index.size() - 2, 3):
		var ia: int = index[i]
		var ib: int = index[i + 1]
		var ic: int = index[i + 2]
		var fn: Vector3 = (verts[ib] - verts[ia]).cross(verts[ic] - verts[ia])
		if fn.length_squared() < 1e-14:
			continue
		if fn.dot(orig[ia] + orig[ib] + orig[ic]) < 0.0:
			fn = -fn
		for v in [ia, ib, ic]:
			var key := Vector3i((verts[v] * 4096.0).round())
			if not around.has(key):
				around[key] = []
			(around[key] as Array).append(fn)

static func outline_material() -> ShaderMaterial:
	if _outline_mat == null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = load(OUTLINE)
	return _outline_mat

static func outline(m: Material, closed := false) -> void:
	var sm := m as ShaderMaterial
	if sm == null or sm.shader == null or sm.next_pass != null:
		return
	if sm.has_meta(&"no_outline"):
		return
	var path := sm.shader.resource_path
	if path == TOON or (closed and path == TOON_2SIDED):
		sm.next_pass = outline_material()

static func add_outlines(mesh: Mesh, closed := false) -> void:
	if mesh == null:
		return
	for s in mesh.get_surface_count():
		outline(mesh.surface_get_material(s), closed)

static func toonify(mesh: Mesh, force_double_sided := false) -> Mesh:
	if mesh == null:
		return null
	var shader_one := load(TOON) as Shader
	var shader_two := load(TOON_2SIDED) as Shader
	for s in mesh.get_surface_count():
		var src := mesh.surface_get_material(s)
		if not (src is StandardMaterial3D):
			continue
		var sm := src as StandardMaterial3D
		if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and sm.albedo_texture != null:
			mesh.surface_set_material(s, cutout_material(sm.albedo_color, sm.albedo_texture))
			continue
		var two: bool = force_double_sided or sm.cull_mode == BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(s, toon_material(sm.albedo_color, sm.albedo_texture,
				sm.vertex_color_use_as_albedo, two, shader_one, shader_two))
	return mesh

static func toon_material(color: Color, texture: Texture2D = null,
		vertex_color := false, double_sided := false,
		shader_one: Shader = null, shader_two: Shader = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if double_sided:
		m.shader = shader_two if shader_two != null else load(TOON_2SIDED)
	else:
		m.shader = shader_one if shader_one != null else load(TOON)
	m.set_shader_parameter("albedo_color", color)
	if texture != null:
		m.set_shader_parameter("albedo_texture", texture)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	outline(m)
	return m

static func cutout_material(color: Color, texture: Texture2D, cut := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(TOON_CUTOUT)
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("albedo_texture", texture)
	m.set_shader_parameter("alpha_cut", cut)
	return m
