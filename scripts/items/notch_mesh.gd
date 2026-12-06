class_name HazoNotch
extends RefCounted

const SLOPE := 0.6
enum Keep { NOTCHED, STUMP, TOP }

static var _src := {}
static var _inner := {}
static var _bands := {}

static func build(mesh: Mesh, cut: Dictionary, keep: Keep, inner_color: Color) -> ArrayMesh:
	var src := _source(mesh)
	var y0 := float(cut["y"])
	var dir: Vector2 = cut["dir"]
	var c: Vector2 = cut["c"]
	var depth := float(cut["depth"])
	var s_off := -dir.dot(c) - (float(cut["r"]) - depth)
	var upper := _plane(Vector3(-SLOPE * dir.x, 1.0, -SLOPE * dir.y), -y0 - SLOPE * s_off)
	var lower := _plane(Vector3(-SLOPE * dir.x, -1.0, -SLOPE * dir.y), y0 - SLOPE * s_off)
	var below := _plane(Vector3(0.0, -1.0, 0.0), y0)
	var above := _plane(Vector3(0.0, 1.0, 0.0), -y0)
	var out := ArrayMesh.new()
	var bands := _band_split(mesh, src, cut)
	for si in src["surfaces"].size():
		var surf: Dictionary = src["surfaces"][si]
		var st := _Emit.new(surf["arrays"])
		var a: Dictionary = surf["arrays"]
		var b: Dictionary = bands[si]
		if keep != Keep.TOP:
			st.append(b["below"])
		if keep != Keep.STUMP:
			st.append(b["above"])
		for t in b["band"]:
			var poly := [_vert(a, a["idx"][t * 3]), _vert(a, a["idx"][t * 3 + 1]), _vert(a, a["idx"][t * 3 + 2])]
			match keep:
				Keep.NOTCHED:
					var parts := _split(poly, upper)
					st.add(parts[0])
					st.add(_split(parts[1], lower)[0])
				Keep.STUMP:
					st.add(_split(_split(poly, below)[0], lower)[0])
				Keep.TOP:
					st.add(_split(_split(poly, above)[0], upper)[0])
		st.commit(out, surf["material"])
	var hull: PackedVector2Array = cut["hull"]
	var s_line := Vector3(dir.x, dir.y, s_off)
	var in_v := _clip2(hull, s_line, true)
	var flat := _clip2(hull, s_line, false)
	var caps := _Emit.new({})
	var wind: float = src["wind"]
	var up_n := Vector3(SLOPE * dir.x, -1.0, SLOPE * dir.y).normalized()
	var low_n := Vector3(SLOPE * dir.x, 1.0, SLOPE * dir.y).normalized()
	if keep != Keep.STUMP:
		caps.cap(in_v, func(p: Vector2) -> float: return y0 + SLOPE * (p.dot(dir) + s_off), up_n, wind)
	if keep != Keep.TOP:
		caps.cap(in_v, func(p: Vector2) -> float: return y0 - SLOPE * (p.dot(dir) + s_off), low_n, wind)
	if keep == Keep.STUMP:
		caps.cap(flat, func(_p: Vector2) -> float: return y0, Vector3.UP, wind)
	elif keep == Keep.TOP:
		caps.cap(flat, func(_p: Vector2) -> float: return y0, Vector3.DOWN, wind)
	var wood: Material = src["surfaces"][0]["material"] if not src["surfaces"].is_empty() else null
	caps.commit(out, _inner_material(wood, inner_color))
	return out

static func hull_of(pts: PackedVector2Array, c: Vector2, r: float) -> PackedVector2Array:
	if pts.size() >= 3:
		var h := Geometry2D.convex_hull(pts)
		if h.size() >= 4:
			h.remove_at(h.size() - 1)
			return h
	var circle := PackedVector2Array()
	for i in 10:
		circle.append(c + Vector2.from_angle(TAU * i / 10.0) * r)
	return circle

static func _band_split(mesh: Mesh, src: Dictionary, cut: Dictionary) -> Array:
	var y0 := float(cut["y"])
	var c: Vector2 = cut["c"]
	var reach := 0.0
	for p in (cut["hull"] as PackedVector2Array):
		reach = maxf(reach, p.distance_to(c))
	var half := SLOPE * (reach + 1.2 * float(cut["r"])) + 0.02
	var key := "%d:%.3f:%.3f" % [mesh.get_instance_id(), y0, half]
	if _bands.has(key):
		return _bands[key]
	var lo := y0 - half
	var hi := y0 + half
	var out := []
	for surf in src["surfaces"]:
		var a: Dictionary = surf["arrays"]
		var v: PackedVector3Array = a["v"]
		var idx: PackedInt32Array = a["idx"]
		var below := _Emit.new(a)
		var above := _Emit.new(a)
		var band := PackedInt32Array()
		for t in int(a["count"]):
			var ya := v[idx[t * 3]].y
			var yb := v[idx[t * 3 + 1]].y
			var yc := v[idx[t * 3 + 2]].y
			if maxf(ya, maxf(yb, yc)) < lo:
				below.add_tri(a, t)
			elif minf(ya, minf(yb, yc)) > hi:
				above.add_tri(a, t)
			else:
				band.append(t)
		out.append({"below": below, "above": above, "band": band})
	_bands[key] = out
	return out

static func _source(mesh: Mesh) -> Dictionary:
	var id := mesh.get_instance_id()
	if _src.has(id):
		return _src[id]
	var surfaces := []
	var wind := -1.0
	var wind_found := false
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(v.size())
			for i in v.size():
				idx[i] = i
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		if not wind_found and not nrm.is_empty():
			for t in range(0, idx.size() - 2, 3):
				var cr := (v[idx[t + 1]] - v[idx[t]]).cross(v[idx[t + 2]] - v[idx[t]])
				if cr.length() > 1e-8:
					wind = signf(cr.dot(nrm[idx[t]]))
					wind_found = true
					break
		var d := {"v": v, "n": nrm, "idx": idx, "count": idx.size() / 3,
				"col": arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray(),
				"uv": arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array(),
				"uv2": arr[Mesh.ARRAY_TEX_UV2] if arr[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()}
		surfaces.append({"arrays": d, "material": mesh.surface_get_material(s)})
	_src[id] = {"surfaces": surfaces, "wind": wind}
	return _src[id]

static func _inner_material(wood: Material, color: Color) -> Material:
	if wood == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		return m
	if _inner.has(wood):
		return _inner[wood]
	var m := wood.duplicate() as Material
	if m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter(&"albedo_color", color)
		(m as ShaderMaterial).set_shader_parameter(&"albedo_texture", null)
		(m as ShaderMaterial).set_shader_parameter(&"use_vertex_color", false)
	elif m is BaseMaterial3D:
		(m as BaseMaterial3D).albedo_color = color
		(m as BaseMaterial3D).albedo_texture = null
		(m as BaseMaterial3D).vertex_color_use_as_albedo = false
	_inner[wood] = m
	return m

static func _plane(n: Vector3, d: float) -> Vector4:
	return Vector4(n.x, n.y, n.z, d)

static func _vert(a: Dictionary, i: int) -> Array:
	return [a["v"][i],
			a["n"][i] if not a["n"].is_empty() else null,
			a["col"][i] if not a["col"].is_empty() else null,
			a["uv"][i] if not a["uv"].is_empty() else null,
			a["uv2"][i] if not a["uv2"].is_empty() else null]

static func _lerp(a: Array, b: Array, t: float) -> Array:
	var out := [(a[0] as Vector3).lerp(b[0], t), null, null, null, null]
	if a[1] != null:
		out[1] = (a[1] as Vector3).lerp(b[1], t).normalized()
	if a[2] != null:
		out[2] = (a[2] as Color).lerp(b[2], t)
	if a[3] != null:
		out[3] = (a[3] as Vector2).lerp(b[3], t)
	if a[4] != null:
		out[4] = (a[4] as Vector2).lerp(b[4], t)
	return out

static func _split(poly: Array, pl: Vector4) -> Array:
	if poly.size() < 3:
		return [[], []]
	var f := []
	var all_in := true
	var all_out := true
	for v in poly:
		var p: Vector3 = v[0]
		var x := pl.x * p.x + pl.y * p.y + pl.z * p.z + pl.w
		f.append(x)
		all_in = all_in and x >= 0.0
		all_out = all_out and x < 0.0
	if all_in:
		return [poly, []]
	if all_out:
		return [[], poly]
	var keep := []
	var rest := []
	var n := poly.size()
	for i in n:
		var j := (i + 1) % n
		var fa: float = f[i]
		var fb: float = f[j]
		if fa >= 0.0:
			keep.append(poly[i])
		else:
			rest.append(poly[i])
		if (fa >= 0.0) != (fb >= 0.0):
			var m := _lerp(poly[i], poly[j], fa / (fa - fb))
			keep.append(m)
			rest.append(m)
	return [keep, rest]

static func _clip2(poly: PackedVector2Array, l: Vector3, positive: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	var sg := 1.0 if positive else -1.0
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var fa := sg * (l.x * a.x + l.y * a.y + l.z)
		var fb := sg * (l.x * b.x + l.y * b.y + l.z)
		if fa > 0.0:
			out.append(a)
		if (fa > 0.0) != (fb > 0.0):
			out.append(a.lerp(b, fa / (fa - fb)))
	return out if out.size() >= 3 else PackedVector2Array()

class _Emit:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var has_n := false
	var has_col := false
	var has_uv := false
	var has_uv2 := false

	func _init(src: Dictionary) -> void:
		has_n = not src.get("n", PackedVector3Array()).is_empty()
		has_col = not src.get("col", PackedColorArray()).is_empty()
		has_uv = not src.get("uv", PackedVector2Array()).is_empty()
		has_uv2 = not src.get("uv2", PackedVector2Array()).is_empty()

	func add_tri(a: Dictionary, t: int) -> void:
		for k in 3:
			var i: int = a["idx"][t * 3 + k]
			v.append(a["v"][i])
			if has_n:
				n.append(a["n"][i])
			if has_col:
				col.append(a["col"][i])
			if has_uv:
				uv.append(a["uv"][i])
			if has_uv2:
				uv2.append(a["uv2"][i])

	func append(o: _Emit) -> void:
		v.append_array(o.v)
		n.append_array(o.n)
		col.append_array(o.col)
		uv.append_array(o.uv)
		uv2.append_array(o.uv2)

	func add(poly: Array) -> void:
		for i in range(1, poly.size() - 1):
			for vert in [poly[0], poly[i], poly[i + 1]]:
				v.append(vert[0])
				if has_n:
					n.append(vert[1])
				if has_col:
					col.append(vert[2])
				if has_uv:
					uv.append(vert[3])
				if has_uv2:
					uv2.append(vert[4])

	func cap(poly: PackedVector2Array, y: Callable, normal: Vector3, wind: float) -> void:
		if poly.size() < 3:
			return
		has_n = true
		has_uv = true
		var pts := []
		for p in poly:
			pts.append(Vector3(p.x, y.call(p), p.y))
		for i in range(1, pts.size() - 1):
			var a: Vector3 = pts[0]
			var b: Vector3 = pts[i]
			var c: Vector3 = pts[i + 1]
			if (b - a).cross(c - a).dot(normal) * wind < 0.0:
				var tmp := b
				b = c
				c = tmp
			for p in [a, b, c]:
				v.append(p)
				n.append(normal)
				uv.append(Vector2(p.x, p.z))

	func commit(mesh: ArrayMesh, material: Material) -> void:
		if v.size() < 3:
			return
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		if has_n:
			arr[Mesh.ARRAY_NORMAL] = n
		if has_col:
			arr[Mesh.ARRAY_COLOR] = col
		if has_uv:
			arr[Mesh.ARRAY_TEX_UV] = uv
		if has_uv2:
			arr[Mesh.ARRAY_TEX_UV2] = uv2
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if material != null:
			mesh.surface_set_material(mesh.get_surface_count() - 1, material)
