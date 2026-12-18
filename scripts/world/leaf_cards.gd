class_name HazoLeafCards
extends RefCounted

const SHADER := "res://shaders/leaf_card.gdshader"
const ATLAS := "res://assets/BinbunGrass/src/texture/basic/grass_basic_atlas.png"
const DENSITY := 44.0
const MIN_CARDS := 10
const MAX_CARDS := 220
const SIZE_OF_RADIUS := 0.42
const MIN_SIZE := 0.22
const MAX_SIZE := 0.75
const SINK_MIN := 0.4
const SINK_MAX := 0.6
const ROUND := 1.0

static func is_leaf(m: Material) -> bool:
	var sm := m as ShaderMaterial
	if sm == null:
		return false
	var c = sm.get_shader_parameter("albedo_color")
	if not (c is Color):
		return false
	var col := c as Color
	return col.g > col.r * 1.1 and col.g > col.b * 1.1

static func dress(mesh: Mesh, seed: int) -> Mesh:
	if mesh == null:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := ArrayMesh.new()
	var cards := _CardBuilder.new()
	var leaf_color := Color()
	for s in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var mat := mesh.surface_get_material(s)
		if is_leaf(mat) and mesh.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
			leaf_color = (mat as ShaderMaterial).get_shader_parameter("albedo_color")
			mat = mat.duplicate()
			mat.next_pass = null
			mat.set_meta(&"no_outline", true)
			_round_and_scatter(arrays, rng, cards)
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arrays)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	if cards.count == 0:
		return mesh
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cards.arrays(), [], {}, flags)
	out.surface_set_material(out.get_surface_count() - 1, material(leaf_color))
	return out

static var _mats := {}

static func material(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("shape_atlas", load(ATLAS))
	_mats[key] = m
	return m

static func _round_and_scatter(arrays: Array, rng: RandomNumberGenerator,
		cards: _CardBuilder) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx = arrays[Mesh.ARRAY_INDEX]
	var index: PackedInt32Array = idx if idx != null else PackedInt32Array(range(verts.size()))
	if index.is_empty():
		index = PackedInt32Array(range(verts.size()))

	var parent := PackedInt32Array(range(verts.size()))
	var by_pos := {}
	for v in verts.size():
		var key := Vector3i((verts[v] * 1024.0).round())
		if by_pos.has(key):
			_union(parent, v, by_pos[key])
		else:
			by_pos[key] = v
	for i in range(0, index.size() - 2, 3):
		_union(parent, index[i], index[i + 1])
		_union(parent, index[i], index[i + 2])

	var sums := {}
	for v in verts.size():
		var r := _find(parent, v)
		if not sums.has(r):
			sums[r] = [Vector3.ZERO, 0, 0.0, 0.0]
		sums[r][0] += verts[v]
		sums[r][1] += 1
	var centre := {}
	for r in sums:
		centre[r] = (sums[r][0] as Vector3) / float(sums[r][1])
	for v in verts.size():
		var r := _find(parent, v)
		sums[r][3] = maxf(sums[r][3], verts[v].distance_to(centre[r]))

	if normals.size() == verts.size():
		for v in verts.size():
			var radial: Vector3 = verts[v] - centre[_find(parent, v)]
			if radial.length_squared() > 1e-8:
				normals[v] = normals[v].lerp(radial.normalized(), ROUND).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null

	var tris := {}
	for i in range(0, index.size() - 2, 3):
		var a := verts[index[i]]
		var area := (verts[index[i + 1]] - a).cross(verts[index[i + 2]] - a).length() * 0.5
		if area <= 0.0:
			continue
		var r := _find(parent, index[i])
		if not tris.has(r):
			tris[r] = [[], []]
		sums[r][2] += area
		tris[r][0].append(i)
		tris[r][1].append(sums[r][2])

	for r in tris:
		var area: float = sums[r][2]
		var radius: float = sums[r][3]
		if radius < 0.05:
			continue
		var n := clampi(int(area * DENSITY), MIN_CARDS, MAX_CARDS)
		var size := clampf(radius * SIZE_OF_RADIUS, MIN_SIZE, MAX_SIZE)
		var firsts := PackedInt32Array(tris[r][0])
		var cum := PackedFloat32Array(tris[r][1])
		for k in n:
			var t := cum.bsearch(rng.randf() * area)
			t = mini(t, firsts.size() - 1)
			var i := firsts[t]
			var u := rng.randf()
			var w := rng.randf()
			if u + w > 1.0:
				u = 1.0 - u
				w = 1.0 - w
			var p := verts[index[i]] * (1.0 - u - w) + verts[index[i + 1]] * u + verts[index[i + 2]] * w
			var o: Vector3 = p - centre[r]
			if o.length_squared() < 1e-8:
				continue
			o = o.normalized()
			var h := size * rng.randf_range(0.8, 1.2)
			var base := p - o * h * rng.randf_range(SINK_MIN, SINK_MAX)
			cards.add(base, o, h, rng.randi_range(0, 3), rng.randf_range(0.86, 1.08))

static func _find(parent: PackedInt32Array, v: int) -> int:
	while parent[v] != v:
		parent[v] = parent[parent[v]]
		v = parent[v]
	return v

static func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[ra] = rb

class _CardBuilder:
	var count := 0
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var colors := PackedColorArray()
	var custom := PackedFloat32Array()
	var index := PackedInt32Array()

	func add(base: Vector3, out: Vector3, h: float, tuft: int, shade: float) -> void:
		var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		var corners := [
			[Vector2(0, 0), base + out * h - side * h * 0.5],
			[Vector2(1, 0), base + out * h + side * h * 0.5],
			[Vector2(1, 1), base + side * h * 0.5],
			[Vector2(0, 1), base - side * h * 0.5],
		]
		var first := verts.size()
		for c in corners:
			verts.append(c[1])
			normals.append(out)
			uvs.append(c[0])
			uv2s.append(Vector2(tuft, 0))
			colors.append(Color(shade, shade, shade))
			custom.append_array([base.x, base.y, base.z, h])
		index.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
		count += 1

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_NORMAL] = normals
		a[Mesh.ARRAY_TEX_UV] = uvs
		a[Mesh.ARRAY_TEX_UV2] = uv2s
		a[Mesh.ARRAY_COLOR] = colors
		a[Mesh.ARRAY_CUSTOM0] = custom
		a[Mesh.ARRAY_INDEX] = index
		return a
