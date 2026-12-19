class_name HazoPower
extends RefCounted

const WIRE := &"copper_wire"
const PIPE := &"item_pipe"
const TICK := 0.25
const MAX_RUN := 60.0
const MAX_BENDS := 24
const GUARD := 8.0
const BATTERY_CAP := 600.0
const CHARGE_RATE := 2.0
const BULB_DRAW := 1.0
const PRESS := 1.0
const PIPE_END := 1.6
const PIPE_SHAPES := ["station", "fire", "mount"]

const WIRE_R := 0.012
const PIPE_R := 0.035
const C_WIRE := Color(0.10, 0.10, 0.11)
const C_PIPE := Color(0.42, 0.43, 0.42)

static func is_link(type: StringName) -> bool:
	return type == WIRE or type == PIPE

static func pipeable(type: StringName) -> bool:
	return HazoBuilding.shape_of(type) in PIPE_SHAPES

static func port_pos(p: Dictionary, port: String) -> Vector3:
	var box := HazoBuilding.box_for(p)
	if box.is_empty():
		return Vector3.ZERO
	var local: Vector3 = HazoElectrics.ports(p["type"]).get(port, Vector3.ZERO)
	return (box["xform"] as Transform3D) * local

static func centre(p: Dictionary) -> Vector3:
	var box := HazoBuilding.box_for(p)
	return Vector3.ZERO if box.is_empty() else (box["xform"] as Transform3D).origin

static func run_length(pts: Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector3).distance_to(pts[i - 1])
	return total

static func cost(pts: Array) -> int:
	return maxi(1, ceili(run_length(pts) - 0.001))

static func wire_at(b: HazoBuilding, id: int, port: String) -> int:
	for p in b.pieces.values():
		if p["type"] == WIRE and ((int(p["a"]) == id and str(p["ap"]) == port) \
				or (int(p["b"]) == id and str(p["bp"]) == port)):
			return int(p["id"])
	return -1

static func links_on(b: HazoBuilding, id: int) -> Array:
	var out := []
	for p in b.pieces.values():
		if is_link(p["type"]) and (int(p["a"]) == id or int(p["b"]) == id):
			out.append(int(p["id"]))
	return out

static func piped(b: HazoBuilding, x: int, y: int) -> bool:
	for p in b.pieces.values():
		if p["type"] == PIPE and ((int(p["a"]) == x and int(p["b"]) == y) \
				or (int(p["a"]) == y and int(p["b"]) == x)):
			return true
	return false

static func areas(b: HazoBuilding) -> Array:
	if not b._areas_dirty:
		return b._areas
	b._areas_dirty = false
	var parent := {}
	var root_of := func(x: int) -> int:
		var r := x
		while parent.has(r) and int(parent[r]) != r:
			r = int(parent[r])
		return r
	for p in b.pieces.values():
		if p["type"] == PIPE:
			var ra: int = root_of.call(int(p["a"]))
			var rb: int = root_of.call(int(p["b"]))
			if ra != rb:
				parent[ra] = rb
	var owner_of := {}
	var ids := b.pieces.keys()
	ids.sort()
	for id in ids:
		var p: Dictionary = b.pieces[id]
		if p["type"] == &"grinder":
			var r: int = root_of.call(int(id))
			if not owner_of.has(r):
				owner_of[r] = str(p.get("owner", ""))
	var out := []
	if not owner_of.is_empty():
		for id in ids:
			var p: Dictionary = b.pieces[id]
			if is_link(p["type"]):
				continue
			var r: int = root_of.call(int(id))
			if owner_of.has(r):
				out.append({"at": centre(p), "owner": owner_of[r]})
	b._areas = out
	return out

static func guarded(b: HazoBuilding, at: Vector3) -> bool:
	for a in areas(b):
		if (a["at"] as Vector3).distance_to(at) <= GUARD:
			return true
	return false

static func foreign(b: HazoBuilding, at: Vector3, who: String) -> bool:
	for a in areas(b):
		if (a["at"] as Vector3).distance_to(at) <= GUARD and str(a["owner"]) != who:
			return true
	return false

static func _key(id: int, port: String) -> String:
	return "%d:%s" % [id, port]

static func _feeds(b: HazoBuilding) -> Dictionary:
	var feed := {}
	for p in b.pieces.values():
		if p["type"] == WIRE:
			feed[_key(int(p["b"]), str(p["bp"]))] = _key(int(p["a"]), str(p["ap"]))
	return feed

static func fueled(p: Dictionary) -> bool:
	if float(p.get("burn", 0.0)) > 0.0:
		return true
	for s in p.get("slots", []):
		if not s.is_empty() and HazoElectrics.OIL.has(s["id"]):
			return true
	return false

static func solve(b: HazoBuilding, feed: Dictionary, charge: bool, pressed: Dictionary) -> Dictionary:
	var devs := []
	for p in b.pieces.values():
		if HazoElectrics.is_device(p["type"]):
			devs.append(p)
	var on := {}
	var fed := func(id: int, port: String) -> bool:
		var k := _key(id, port)
		return feed.has(k) and on.has(feed[k])
	for _i in devs.size() + 2:
		var grew := false
		for p in devs:
			var id := int(p["id"])
			var outs := []
			match p["type"]:
				&"generator":
					if fueled(p):
						outs = ["out"]
				&"battery_module":
					if fed.call(id, "in") or (charge and float(p.get("charge", 0.0)) > 0.0):
						outs = ["out"]
				&"bulb_holder":
					if fed.call(id, "in"):
						outs = ["out"]
				&"switch":
					if fed.call(id, "in") and bool(p.get("on", false)):
						outs = ["out"]
				&"button":
					if fed.call(id, "in") and pressed.has(id):
						outs = ["out"]
				&"splitter":
					if fed.call(id, "in"):
						outs = ["out1", "out2", "out3", "out4"]
				&"merger":
					if fed.call(id, "in1") or fed.call(id, "in2") or fed.call(id, "in3") or fed.call(id, "in4"):
						outs = ["out"]
			for port in outs:
				var k := _key(id, port)
				if not on.has(k):
					on[k] = true
					grew = true
		if not grew:
			break
	return on

static func tick(b: HazoBuilding, dt: float, pressed: Dictionary) -> Array:
	var feed := _feeds(b)
	var gen := solve(b, feed, false, pressed)
	var all := solve(b, feed, true, pressed)
	var fed := func(on: Dictionary, id: int, port: String) -> bool:
		var k := _key(id, port)
		return feed.has(k) and on.has(feed[k])
	var down := {}
	for p in b.pieces.values():
		if p["type"] == WIRE and all.has(_key(int(p["a"]), str(p["ap"]))):
			if not down.has(int(p["a"])):
				down[int(p["a"])] = []
			(down[int(p["a"])] as Array).append(int(p["b"]))
	var lit := {}
	var charging := {}
	for p in b.pieces.values():
		var id := int(p["id"])
		if p["type"] == &"bulb_holder":
			var slots: Array = p.get("slots", [])
			if fed.call(all, id, "in") and not slots.is_empty() and not (slots[0] as Dictionary).is_empty():
				lit[id] = true
		elif p["type"] == &"battery_module":
			if fed.call(gen, id, "in") and float(p.get("charge", 0.0)) < BATTERY_CAP:
				charging[id] = true
	var changed := []
	for p in b.pieces.values():
		var id := int(p["id"])
		match p["type"]:
			&"bulb_holder":
				if bool(p.get("lit", false)) != lit.has(id):
					p["lit"] = lit.has(id)
					changed.append(id)
			&"button":
				if bool(p.get("down", false)) != pressed.has(id):
					p["down"] = pressed.has(id)
					changed.append(id)
			&"battery_module":
				var c := float(p.get("charge", 0.0))
				if charging.has(id):
					c = minf(BATTERY_CAP, c + CHARGE_RATE * dt)
				elif not fed.call(all, id, "in") and c > 0.0:
					var bulbs := _loads(down, id, lit, {})
					c = maxf(0.0, c - BULB_DRAW * bulbs * dt)
				p["charge"] = c
				var lvl := ceili(c / BATTERY_CAP * 10.0 - 0.001)
				if int(p.get("lvl", -1)) != lvl:
					p["lvl"] = lvl
					changed.append(id)
			&"generator":
				var need := _loads(down, id, lit, charging)
				var run := fueled(p) and need > 0
				if run:
					var burn := float(p.get("burn", 0.0)) - dt
					if burn <= 0.0:
						burn += _take_oil(p)
						changed.append(id)
					p["burn"] = maxf(burn, 0.0)
				if bool(p.get("run", false)) != run:
					p["run"] = run
					if not changed.has(id):
						changed.append(id)
	return changed

static func _loads(down: Dictionary, from: int, lit: Dictionary, charging: Dictionary) -> int:
	var seen := {from: true}
	var todo: Array = (down.get(from, []) as Array).duplicate()
	var n := 0
	while not todo.is_empty():
		var id := int(todo.pop_back())
		if seen.has(id):
			continue
		seen[id] = true
		if lit.has(id) or charging.has(id):
			n += 1
		todo.append_array(down.get(id, []))
	return n

static func _take_oil(p: Dictionary) -> float:
	for s in p.get("slots", []):
		if not s.is_empty() and HazoElectrics.OIL.has(s["id"]):
			var secs := float(HazoElectrics.OIL[s["id"]])
			s["n"] = int(s["n"]) - 1
			if int(s["n"]) <= 0:
				s.clear()
			return secs
	return 0.0

static func tube(pts: Array, r: float, col: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var c: Vector3 = pts[i]
		var d := c - a
		if d.length() < 0.001:
			continue
		var f := d.normalized()
		var side := f.cross(Vector3.UP)
		if side.length() < 0.1:
			side = f.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(f).normalized()
		for k in sides:
			var t0 := TAU * k / sides
			var t1 := TAU * (k + 1) / sides
			var o0 := (side * cos(t0) + up * sin(t0)) * r
			var o1 := (side * cos(t1) + up * sin(t1)) * r
			var n0 := o0.normalized()
			var n1 := o1.normalized()
			st.set_normal(n0); st.add_vertex(a + o0)
			st.set_normal(n1); st.add_vertex(c + o1)
			st.set_normal(n0); st.add_vertex(c + o0)
			st.set_normal(n0); st.add_vertex(a + o0)
			st.set_normal(n1); st.add_vertex(a + o1)
			st.set_normal(n1); st.add_vertex(c + o1)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()

static func link_node(p: Dictionary) -> Node3D:
	var mi := MeshInstance3D.new()
	var wire: bool = p["type"] == WIRE
	mi.mesh = tube(p.get("pts", []), WIRE_R if wire else PIPE_R, C_WIRE if wire else C_PIPE)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if wire \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi

static func dress(body: Node3D, p: Dictionary) -> void:
	match p["type"]:
		&"bulb_holder":
			var bulb := body.get_node_or_null(^"Bulb") as MeshInstance3D
			if bulb == null:
				bulb = MeshInstance3D.new()
				bulb.name = "Bulb"
				var s := SphereMesh.new()
				s.radius = 0.045
				s.height = 0.09
				bulb.mesh = s
				bulb.position = Vector3(0, 0.03, 0)
				body.add_child(bulb)
				var light := OmniLight3D.new()
				light.name = "Light"
				light.light_color = Color(1.0, 0.86, 0.6)
				light.light_energy = 1.4
				light.omni_range = 8.0
				light.shadow_enabled = true
				light.position = Vector3(0, 0.12, 0)
				body.add_child(light)
			var slots: Array = p.get("slots", [])
			bulb.visible = not slots.is_empty() and not (slots[0] as Dictionary).is_empty()
			var on := bulb.visible and bool(p.get("lit", false))
			var m := StandardMaterial3D.new()
			m.albedo_color = HazoElectrics.C_GLASS if on else Color(0.8, 0.8, 0.75, 0.6)
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if on else BaseMaterial3D.TRANSPARENCY_ALPHA
			if on:
				m.emission_enabled = true
				m.emission = Color(1.0, 0.85, 0.55)
				m.emission_energy_multiplier = 3.0
			bulb.material_override = m
			(body.get_node(^"Light") as OmniLight3D).visible = on and not Net.dedicated
		&"switch":
			var lever := _part(body, "Lever", Vector3(0.03, 0.05, 0.03), Color(0.2, 0.2, 0.2))
			lever.position = Vector3(0, 0.01, 0)
			lever.rotation = Vector3(deg_to_rad(-30.0 if bool(p.get("on", false)) else 30.0), 0, 0)
		&"button":
			var cap := _part(body, "Cap", Vector3(0.05, 0.03, 0.05), HazoElectrics.C_RED)
			cap.position = Vector3(0, 0.0 if bool(p.get("down", false)) else 0.015, 0)
		&"battery_module":
			var lvl := clampi(int(p.get("lvl", 0)), 0, 10)
			var bar := _part(body, "Gauge", Vector3(0.2, 0.012, 0.04), Color(0.3, 1.0, 0.45), 2.0)
			bar.visible = lvl > 0
			bar.scale = Vector3(maxf(lvl / 10.0, 0.01), 1, 1)
			bar.position = Vector3(0.05 - 0.1 * (1.0 - lvl / 10.0), 0.135, -0.08)
		&"generator":
			var smoke := body.get_node_or_null(^"Smoke") as CPUParticles3D
			if smoke == null:
				smoke = CPUParticles3D.new()
				smoke.name = "Smoke"
				smoke.amount = 10
				smoke.lifetime = 1.4
				smoke.direction = Vector3.UP
				smoke.spread = 15.0
				smoke.gravity = Vector3(0, 0.4, 0)
				smoke.initial_velocity_min = 0.3
				smoke.initial_velocity_max = 0.6
				smoke.scale_amount_min = 0.6
				smoke.scale_amount_max = 1.4
				var q := QuadMesh.new()
				q.size = Vector2(0.12, 0.12)
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
				m.albedo_color = Color(0.35, 0.35, 0.35, 0.35)
				q.material = m
				smoke.mesh = q
				smoke.position = Vector3(0.3, 0.25, -0.2)
				body.add_child(smoke)
			smoke.emitting = bool(p.get("run", false)) and not Net.dedicated

static func _part(body: Node3D, name: String, size: Vector3, col: Color, glow: float = 0.0) -> MeshInstance3D:
	var mi := body.get_node_or_null(NodePath(name)) as MeshInstance3D
	if mi != null:
		return mi
	mi = MeshInstance3D.new()
	mi.name = name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	mi.material_override = m
	body.add_child(mi)
	return mi
