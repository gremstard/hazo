class_name HazoWorked
extends Node3D

const REGROW := 900.0
const NOTCH_HEIGHT := 0.5
const FALL := 2.6
const LIE := 25.0
const SINK := 3.0
const MAX_DENTS := 24
const SHRINK_TO := 0.4
const REMOVE_R := 0.2
const RECHECK := 1.0

const _CARVE := preload("res://shaders/toon_prop_carve.gdshader")
const _CARVE_ORE := preload("res://shaders/toon_prop_carve_ore.gdshader")
const INNER_WOOD := Color(0.86, 0.70, 0.46)
const INNER_STONE := Color(0.70, 0.70, 0.72)

var instancer: Node3D
var library: Resource
var use: HazoUse

var entries := {}
var _copies := {}
var _trunks := {}
var _recheck_t := 0.0
var _drop_queued := false

func _ready() -> void:
	if instancer != null:
		library = instancer.get("library")
	Net.register_worked(self)

func _exit_tree() -> void:
	Net.register_worked(null)

const _EPOCH := 1.0e6

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0 + _EPOCH

func server_work(key: String, item: int, xf: Transform3D, k: Dictionary, size: Vector3,
		want: int, point: Vector3, from: Vector3) -> int:
	var e: Dictionary = entries.get(key, {})
	if e.is_empty():
		var tree: bool = k.get("kind", "") == "wood" and k.get("trunk", false)
		e = {"item": item, "xf": xf, "mode": "fell" if tree else "chip",
				"full": HazoUse.pool_size(k, size), "left": 0, "dir": Vector2.RIGHT,
				"dents": [], "felled_at": -1.0, "dry_at": -1.0}
		e["left"] = e["full"]
		var to := xf.basis.inverse() * (from - xf.origin)
		var d := Vector2(to.x, to.z)
		e["dir"] = d.normalized() if d.length() > 0.001 else Vector2.RIGHT
		entries[key] = e
	var got := mini(want, int(e["left"]))
	if got <= 0:
		return 0
	e["left"] = int(e["left"]) - got
	if e["mode"] == "chip":
		var dents: Array = e["dents"]
		var s := _scale_of(e)
		var local := (e["xf"] as Transform3D).affine_inverse() * point
		local = local / maxf(s, 0.01)
		var r := (0.13 + 0.035 * got) / maxf(xf.basis.get_scale().x * s, 0.01)
		dents.append(Vector4(local.x, local.y, local.z, r))
		while dents.size() > MAX_DENTS:
			dents.pop_front()
	if int(e["left"]) <= 0:
		e["dry_at"] = _now()
		if e["mode"] == "fell":
			e["felled_at"] = _now()
	Net.send_worked(key, to_wire(e))
	_apply(key)
	return got

func _server_regrow() -> void:
	var now := _now()
	for key in entries:
		var e: Dictionary = entries[key]
		if float(e["dry_at"]) >= 0.0 and now - float(e["dry_at"]) > REGROW:
			e["left"] = e["full"]
			e["dents"] = []
			e["felled_at"] = -1.0
			e["dry_at"] = -1.0
			Net.send_worked(key, to_wire(e))
			_apply(key)

static func whole(e: Dictionary) -> bool:
	return int(e["left"]) >= int(e["full"]) and (e["dents"] as Array).is_empty()

func to_wire(e: Dictionary) -> Dictionary:
	var now := _now()
	var w := e.duplicate()
	w["felled_age"] = now - float(e["felled_at"]) if float(e["felled_at"]) >= 0.0 else -1.0
	w["dry_age"] = now - float(e["dry_at"]) if float(e["dry_at"]) >= 0.0 else -1.0
	w.erase("felled_at")
	w.erase("dry_at")
	return w

func from_wire(w: Dictionary) -> Dictionary:
	var now := _now()
	var e := w.duplicate()
	e["felled_at"] = now - float(w["felled_age"]) if float(w.get("felled_age", -1.0)) >= 0.0 else -1.0
	e["dry_at"] = now - float(w["dry_age"]) if float(w.get("dry_age", -1.0)) >= 0.0 else -1.0
	e.erase("felled_age")
	e.erase("dry_age")
	return e

func on_entry(key: String, w: Dictionary) -> void:
	entries[key] = from_wire(w)
	_apply(key)

func state() -> Dictionary:
	var out := {}
	for key in entries:
		out[key] = to_wire(entries[key])
	return out

func on_state(all: Dictionary) -> void:
	for key in all:
		on_entry(key, all[key])

func to_save() -> Array:
	var out := []
	for key in entries:
		var e: Dictionary = entries[key]
		if whole(e):
			continue
		var w := to_wire(e)
		var xf: Transform3D = e["xf"]
		var dents := []
		for d in e["dents"]:
			dents.append([d.x, d.y, d.z, d.w])
		out.append({"key": key, "item": e["item"], "mode": e["mode"], "full": e["full"],
				"left": e["left"], "dir": [e["dir"].x, e["dir"].y], "dents": dents,
				"xf": [xf.basis.x.x, xf.basis.x.y, xf.basis.x.z, xf.basis.y.x, xf.basis.y.y,
					xf.basis.y.z, xf.basis.z.x, xf.basis.z.y, xf.basis.z.z,
					xf.origin.x, xf.origin.y, xf.origin.z],
				"felled_age": w["felled_age"], "dry_age": w["dry_age"]})
	return out

func from_save(list: Array) -> void:
	for s in list:
		if not (s is Dictionary) or not s.has("key"):
			continue
		var x: Array = s["xf"]
		var xf := Transform3D(Basis(Vector3(x[0], x[1], x[2]), Vector3(x[3], x[4], x[5]),
				Vector3(x[6], x[7], x[8])), Vector3(x[9], x[10], x[11]))
		var dents := []
		for d in s["dents"]:
			dents.append(Vector4(d[0], d[1], d[2], d[3]))
		var felled := float(s.get("felled_age", -1.0))
		if felled >= 0.0:
			felled = maxf(felled, FALL + LIE + SINK + 1.0)
		on_entry(str(s["key"]), {"item": int(s["item"]), "xf": xf, "mode": str(s["mode"]),
				"full": int(s["full"]), "left": int(s["left"]),
				"dir": Vector2(s["dir"][0], s["dir"][1]), "dents": dents,
				"felled_age": felled, "dry_age": float(s.get("dry_age", -1.0))})

func _process(delta: float) -> void:
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		_server_regrow()
	_recheck_t -= delta
	if _recheck_t <= 0.0:
		_recheck_t = RECHECK
		for key in entries:
			_take_original(entries[key])
		_drop_original_bodies()
	for key in _copies:
		_animate_fall(key)

func _take_original(e: Dictionary) -> void:
	if instancer != null and instancer.has_method(&"remove_instances_in_sphere"):
		instancer.call(&"remove_instances_in_sphere", (e["xf"] as Transform3D).origin, REMOVE_R)

func _drop_original_bodies() -> void:
	_drop_queued = false
	if instancer == null or entries.is_empty():
		return
	for b in instancer.find_children("*", "VoxelInstancerRigidBody", true, false):
		var body := b as CollisionObject3D
		if body == null or body.is_queued_for_deletion() or not body.has_method(&"get_library_item_id"):
			continue
		var key := HazoUse.pool_key(int(body.call(&"get_library_item_id")), body.global_position)
		if not entries.has(key):
			continue
		if body.has_method(&"detach_and_destroy"):
			body.call(&"detach_and_destroy")
		else:
			body.collision_layer = 0
			body.collision_mask = 0

static func _scale_of(e: Dictionary) -> float:
	if e["mode"] != "chip":
		return 1.0
	var p := 1.0 - float(e["left"]) / maxf(1.0, float(e["full"]))
	return lerpf(1.0, SHRINK_TO, p)

func _item(id: int) -> Resource:
	return library.call(&"get_item", id) if library != null else null

func _apply(key: String) -> void:
	var e: Dictionary = entries[key]
	_take_original(e)
	if not _drop_queued:
		_drop_queued = true
		_drop_original_bodies.call_deferred()
	var c: Dictionary = _copies.get(key, {})
	if c.is_empty():
		c = _build(key, e)
		if c.is_empty():
			return
		_copies[key] = c
	var root: Node3D = c["root"]
	var xf: Transform3D = e["xf"]
	var s := _scale_of(e)
	root.global_transform = Transform3D(xf.basis * Basis.from_scale(Vector3.ONE * s), xf.origin)
	var gone: bool = e["mode"] == "chip" and int(e["left"]) <= 0
	root.visible = not gone
	var body: StaticBody3D = c["body"]
	body.process_mode = Node.PROCESS_MODE_DISABLED if gone else Node.PROCESS_MODE_INHERIT
	body.collision_layer = 0 if gone else int(c["layer"])
	if e["mode"] == "fell":
		var t := _trunk(int(e["item"]), _cut_y(e))
		var progress := 1.0 - float(e["left"]) / maxf(1.0, float(e["full"]))
		var felled := float(e["felled_at"]) >= 0.0
		for m in c["mats"]:
			var sm := m as ShaderMaterial
			sm.set_shader_parameter(&"carve_mode", 1 if progress > 0.0 else 0)
			sm.set_shader_parameter(&"notch_at", Vector3(t["c"].x, _cut_y(e), t["c"].y))
			sm.set_shader_parameter(&"notch_dir", e["dir"])
			sm.set_shader_parameter(&"notch_r", t["r"])
			sm.set_shader_parameter(&"notch_depth", t["r"] * 2.2 * progress)
			sm.set_shader_parameter(&"keep", 1 if felled else 0)
		if felled and not c.has("pivot"):
			_fell(key, e, c, t)
		elif not felled and c.has("pivot"):
			_unfell(c)
	else:
		var dents: Array = e["dents"]
		var arr := PackedVector4Array()
		arr.resize(MAX_DENTS)
		for i in dents.size():
			arr[i] = dents[i]
		for m in c["mats"]:
			var sm := m as ShaderMaterial
			sm.set_shader_parameter(&"carve_mode", 2 if not dents.is_empty() else 0)
			sm.set_shader_parameter(&"dents", arr)
			sm.set_shader_parameter(&"dent_count", dents.size())

func _cut_y(e: Dictionary) -> float:
	return NOTCH_HEIGHT / maxf((e["xf"] as Transform3D).basis.get_scale().y, 0.01)

func _build(key: String, e: Dictionary) -> Dictionary:
	var it := _item(int(e["item"]))
	if it == null or not it.has_method(&"get_mesh"):
		return {}
	var root := Node3D.new()
	root.name = "W_" + key.replace(":", "_")
	add_child(root)
	var c := {"root": root, "mats": []}
	var mesh: Mesh = it.call(&"get_mesh", 0)
	var stone := str(use._kinds.get(int(e["item"]), {}).get("kind", "")) == "stone" if use != null else false
	if mesh != null and not Net.dedicated:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
		c["mesh"] = mi
		c["mats"] = _carve_materials(mi, stone)
	var body := StaticBody3D.new()
	body.set_meta(&"worked", key)
	body.collision_layer = int(it.call(&"get_collision_layer"))
	body.collision_mask = int(it.call(&"get_collision_mask"))
	c["layer"] = body.collision_layer
	var shapes: Array = it.call(&"get_collision_shapes")
	for i in range(0, shapes.size() - 1, 2):
		var cs := CollisionShape3D.new()
		cs.shape = shapes[i]
		cs.transform = shapes[i + 1]
		body.add_child(cs)
	root.add_child(body)
	c["body"] = body
	return c

func _carve_materials(mi: MeshInstance3D, stone: bool) -> Array:
	var out := []
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s) as ShaderMaterial
		if src == null:
			continue
		var m := src.duplicate() as ShaderMaterial
		m.shader = _CARVE_ORE if stone else _CARVE
		m.set_shader_parameter(&"inner_color", INNER_STONE if stone else INNER_WOOD)
		mi.set_surface_override_material(s, m)
		out.append(m)
	return out

func _trunk(item: int, y: float) -> Dictionary:
	var ck := "%d:%.2f" % [item, y]
	if _trunks.has(ck):
		return _trunks[ck]
	var out := {"c": Vector2.ZERO, "r": 0.15}
	var it := _item(item)
	if it == null:
		return out
	var box := AABB()
	var shapes: Array = it.call(&"get_collision_shapes")
	if shapes.size() >= 2 and shapes[0] is BoxShape3D:
		var bs: Vector3 = (shapes[0] as BoxShape3D).size
		box = AABB((shapes[1] as Transform3D).origin - bs * 0.5, bs).grow(0.15)
		out["c"] = Vector2((shapes[1] as Transform3D).origin.x, (shapes[1] as Transform3D).origin.z)
		out["r"] = minf(bs.x, bs.z) * 0.5
	else:
		var best := INF
		for i in range(0, shapes.size() - 2, 2):
			var hull := shapes[i] as ConvexPolygonShape3D
			if hull == null or hull.points.is_empty():
				continue
			var ab := AABB(hull.points[0], Vector3.ZERO)
			for p in hull.points:
				ab = ab.expand(p)
			if y < ab.position.y or y > ab.end.y:
				continue
			var c := ab.get_center()
			if Vector2(c.x, c.z).length() < best:
				best = Vector2(c.x, c.z).length()
				box = ab.grow(0.02)
				out["c"] = Vector2(c.x, c.z)
				out["r"] = minf(ab.size.x, ab.size.z) * 0.5
	var mesh: Mesh = it.call(&"get_mesh", 0)
	var pts := PackedVector2Array()
	if mesh != null:
		for s in mini(1, mesh.get_surface_count()):
			var arr := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n := idx.size() if not idx.is_empty() else v.size()
			for t in range(0, n - 2, 3):
				var tri := [v[idx[t]] if not idx.is_empty() else v[t],
						v[idx[t + 1]] if not idx.is_empty() else v[t + 1],
						v[idx[t + 2]] if not idx.is_empty() else v[t + 2]]
				for e in 3:
					var a: Vector3 = tri[e]
					var b: Vector3 = tri[(e + 1) % 3]
					if (a.y - y) * (b.y - y) < 0.0:
						var p := a.lerp(b, (y - a.y) / (b.y - a.y))
						if box.size == Vector3.ZERO or (p.x > box.position.x and p.x < box.end.x
								and p.z > box.position.z and p.z < box.end.z):
							pts.append(Vector2(p.x, p.z))
	if pts.size() >= 3:
		var c := Vector2.ZERO
		for p in pts:
			c += p
		c /= pts.size()
		var r := 0.0
		for p in pts:
			r += p.distance_to(c)
		out = {"c": c, "r": r / pts.size()}
	_trunks[ck] = out
	return out

func _fell(key: String, e: Dictionary, c: Dictionary, t: Dictionary) -> void:
	var xf: Transform3D = e["xf"]
	var y := _cut_y(e)
	var dir: Vector2 = e["dir"]
	var hinge_obj := Vector3(t["c"].x - dir.x * t["r"], y, t["c"].y - dir.y * t["r"])
	var pivot := Node3D.new()
	pivot.name = "Falling"
	add_child(pivot)
	pivot.global_position = xf * hinge_obj
	var fall := xf.basis * Vector3(-dir.x, 0.0, -dir.y)
	fall.y = 0.0
	fall = fall.normalized() if fall.length() > 0.001 else Vector3.FORWARD
	pivot.set_meta(&"axis", Vector3.UP.cross(fall).normalized())
	pivot.set_meta(&"at", pivot.global_position)
	c["pivot"] = pivot
	if c.has("mesh"):
		var top := MeshInstance3D.new()
		top.mesh = (c["mesh"] as MeshInstance3D).mesh
		pivot.add_child(top)
		top.global_transform = xf
		var mats := _carve_materials(top, false)
		for m in mats:
			(m as ShaderMaterial).set_shader_parameter(&"keep", 2)
			(m as ShaderMaterial).set_shader_parameter(&"notch_at", Vector3(t["c"].x, y, t["c"].y))
		c["top_mats"] = mats
	var body: StaticBody3D = c["body"]
	for child in body.get_children():
		child.queue_free()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = maxf(float(t["r"]), 0.05)
	cyl.height = y
	cs.shape = cyl
	cs.position = Vector3(t["c"].x, y * 0.5, t["c"].y)
	body.add_child(cs)
	_animate_fall(key)

func _unfell(c: Dictionary) -> void:
	if is_instance_valid(c["pivot"]):
		(c["pivot"] as Node).queue_free()
	c.erase("pivot")
	c.erase("top_mats")
	var body: StaticBody3D = c["body"]
	var key: String = body.get_meta(&"worked")
	for child in body.get_children():
		child.queue_free()
	var it := _item(int(entries[key]["item"]))
	var shapes: Array = it.call(&"get_collision_shapes")
	for i in range(0, shapes.size() - 1, 2):
		var cs := CollisionShape3D.new()
		cs.shape = shapes[i]
		cs.transform = shapes[i + 1]
		body.add_child(cs)

func _animate_fall(key: String) -> void:
	var c: Dictionary = _copies[key]
	if not c.has("pivot") or not is_instance_valid(c["pivot"]):
		return
	var e: Dictionary = entries[key]
	var age := _now() - float(e["felled_at"])
	var pivot: Node3D = c["pivot"]
	if age > FALL + LIE + SINK:
		pivot.visible = false
		return
	var k := clampf(age / FALL, 0.0, 1.0)
	var angle := deg_to_rad(86.0) * k * k
	var sink := clampf((age - FALL - LIE) / SINK, 0.0, 1.0) * 2.5
	var at: Vector3 = pivot.get_meta(&"at")
	pivot.global_transform = Transform3D(Basis(pivot.get_meta(&"axis"), angle),
			at + Vector3.DOWN * sink)
