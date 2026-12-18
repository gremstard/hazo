class_name HazoBuilding
extends Node3D

const CELL := 1.0
const REACH := 5.0
const SERVER_REACH := 7.0
const WALL_T := 0.12
const DOOR_T := 0.08
const SLAB_T := 0.10
const DOOR_REACH := 2.8
const OPEN_DOOR_INSET := (WALL_T + DOOR_T) * 0.5 + 0.01 - 0.02

const PIECES := {
	&"fiber_foundation": {"shape": "foundation", "hp": 500.0},
	&"fiber_wall": {"shape": "wall", "hp": 300.0},
	&"fiber_door": {"shape": "door", "hp": 200.0},
	&"fiber_ceiling": {"shape": "ceiling", "hp": 80.0},
	&"wooden_foundation": {"shape": "foundation", "hp": 1000.0},
	&"wooden_wall": {"shape": "wall", "hp": 600.0},
	&"wooden_door": {"shape": "door", "hp": 400.0},
	&"wooden_ceiling": {"shape": "ceiling", "hp": 160.0},
	&"scrap_foundation": {"shape": "foundation", "hp": 2000.0},
	&"scrap_wall": {"shape": "wall", "hp": 1200.0},
	&"scrap_door": {"shape": "door", "hp": 800.0},
	&"scrap_roof": {"shape": "ceiling", "hp": 320.0},
	&"adobe": {"shape": "block", "hp": 700.0},
	&"crude_workstation": {"shape": "station", "hp": 250.0},
	&"scrap_workbench": {"shape": "station", "hp": 600.0, "size": Vector3(1.2, 0.86, 0.65)},
	&"campfire": {"shape": "fire", "hp": 150.0, "size": Vector3(0.8, 0.28, 0.8)},
	&"crude_stove": {"shape": "fire", "hp": 500.0, "size": Vector3(0.8, 0.7, 0.7)},
	&"scrap_stove": {"shape": "fire", "hp": 700.0, "size": Vector3(0.75, 0.6, 0.6)},
	&"fiber_sleeping_bag": {"shape": "bag", "hp": 60.0},
	&"table": {"shape": "station", "hp": 300.0, "size": Vector3(1.1, 0.79, 0.6)},
	&"fire_table": {"shape": "fire", "hp": 700.0, "size": Vector3(1.1, 0.76, 0.6)},
	&"furnace": {"shape": "fire", "hp": 900.0, "size": Vector3(0.9, 0.9, 0.8)},
	&"cast_anvil": {"shape": "station", "hp": 1500.0, "size": Vector3(0.7, 0.5, 0.35)},
}

static func shape_of(type: StringName) -> String:
	return str(PIECES.get(type, {}).get("shape", ""))

static var current: HazoBuilding

var pieces := {}
var _slots := {}
var _next_id := 1
var _nodes := {}

var _ghost: MeshInstance3D
var _ghost_ok: StandardMaterial3D
var _ghost_bad: StandardMaterial3D
var ghost_spec := {}
var door_target := -1
var station_target := -1
var rotate_steps := 0

signal station_opened(id: int)
signal fire_opened(id: int)
signal piece_changed(id: int)

signal door_target_changed

func _ready() -> void:
	current = self
	Net.register_building(self)

func _exit_tree() -> void:
	if current == self:
		current = null
	Net.register_building(null)

static func slot_key(kind: String, s: Vector3i, axis: int = 0) -> String:
	return "%s:%d:%d:%d:%d" % [kind, s.x, s.y, s.z, axis]

static func keys_for(p: Dictionary) -> Array:
	var s: Vector3i = p.get("slot", Vector3i.ZERO)
	match shape_of(p["type"]):
		"foundation", "block":
			return [slot_key("f", s)]
		"ceiling":
			return [slot_key("h", s)]
		"wall":
			return [slot_key("w", s, int(p["axis"]))]
		"door":
			return [slot_key("w", s, int(p["axis"])), slot_key("w", s + Vector3i.UP, int(p["axis"]))]
	return []

func _has(kind: String, s: Vector3i, axis: int = 0) -> bool:
	return _slots.has(slot_key(kind, s, axis))

static func box_for(p: Dictionary) -> Dictionary:
	var s: Vector3i = p.get("slot", Vector3i.ZERO)
	var b := Vector3(s)
	var shape := shape_of(p["type"])
	match shape:
		"foundation", "block":
			return {"xform": Transform3D(Basis(), b + Vector3(0.5, 0.5, 0.5)), "size": Vector3.ONE}
		"ceiling":
			return {"xform": Transform3D(Basis(), b + Vector3(0.5, -SLAB_T * 0.5, 0.5)),
					"size": Vector3(1, SLAB_T, 1)}
		"wall", "door":
			var tall := 2.0 if shape == "door" else 1.0
			var t := DOOR_T if shape == "door" else WALL_T
			var w := 0.96 if shape == "door" else 1.0
			if int(p["axis"]) == 0:
				return {"xform": Transform3D(Basis(), b + Vector3(0.5, tall * 0.5, 0.0)),
						"size": Vector3(w, tall, t)}
			return {"xform": Transform3D(Basis(), b + Vector3(0.0, tall * 0.5, 0.5)),
					"size": Vector3(t, tall, w)}
		"station", "fire":
			var sz: Vector3 = PIECES[p["type"]].get("size", Vector3(0.9, 0.78, 0.6))
			return {"xform": Transform3D(Basis(Vector3.UP, float(p.get("yaw", 0.0))),
					(p["pos"] as Vector3) + Vector3.UP * sz.y * 0.5), "size": sz}
		"bag":
			return {"xform": Transform3D(Basis(Vector3.UP, float(p.get("yaw", 0.0))),
					(p["pos"] as Vector3) + Vector3.UP * 0.07), "size": Vector3(0.8, 0.14, 1.9)}
	return {}

func check(p: Dictionary) -> String:
	if not PIECES.has(p.get("type", &"")):
		return "not buildable"
	var box := box_for(p)
	if not box.is_empty() and HazoWorld.protected((box["xform"] as Transform3D).origin):
		return "monument ground"
	for k in keys_for(p):
		if _slots.has(k):
			return "taken"
	var s: Vector3i = p.get("slot", Vector3i.ZERO)
	var why := ""
	match shape_of(p["type"]):
		"foundation":
			why = _check_ground(s)
		"block":
			why = _block_supported(s)
		"wall", "door":
			why = "" if _wall_supported(s, int(p["axis"])) else "nothing under it"
		"ceiling":
			why = "" if _ceiling_supported(s) else "nothing holding it"
		"station", "fire", "bag":
			why = ""
	if not why.is_empty():
		return why
	return "blocked" if _blocked(p) else ""

func _check_ground(s: Vector3i) -> String:
	var bottom := float(s.y)
	var top := bottom + 1.0
	for o in [Vector2(0.5, 0.5), Vector2(0.05, 0.05), Vector2(0.95, 0.05),
			Vector2(0.05, 0.95), Vector2(0.95, 0.95)]:
		var g := ground_at(Vector2(s.x + o.x, s.z + o.y), top + 2.0)
		if is_nan(g):
			return "no ground"
		if g > top - 0.05:
			return "buried"
		if g < bottom - 0.3:
			return "floating"
	return ""

func _block_supported(s: Vector3i) -> String:
	if _has("f", s + Vector3i.DOWN):
		return ""
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if _has("f", s + d):
			return ""
	var g := _check_ground(s)
	return "" if g in ["", "buried"] else g

func ground_at(xz: Vector2, from_y: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, from_y, xz.y),
			Vector3(xz.x, from_y - 6.0, xz.y))
	var skip := []
	for _i in 4:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var c: Object = hit["collider"]
		if c is HazoPlayer or (c is Node and (c as Node).has_meta(&"structure")) \
				or c.has_method(&"get_library_item_id"):
			skip.append(hit["rid"])
			continue
		return (hit["position"] as Vector3).y
	if HazoWorld.current != null and HazoWorld.current.biomes != null:
		var h: float = HazoWorld.current.biomes.height(xz.x, xz.y)
		if h <= from_y and h > from_y - 6.0:
			return h
	return NAN

func _wall_supported(s: Vector3i, axis: int) -> bool:
	var other := s + (Vector3i(0, 0, -1) if axis == 0 else Vector3i(-1, 0, 0))
	if _has("f", s + Vector3i.DOWN) or _has("f", other + Vector3i.DOWN):
		return true
	if _has("h", s) or _has("h", other):
		return true
	return _has("w", s + Vector3i.DOWN, axis)

func _ceiling_supported(s: Vector3i) -> bool:
	var below := s + Vector3i.DOWN
	if _has("w", below, 0) or _has("w", below + Vector3i(0, 0, 1), 0) \
			or _has("w", below, 1) or _has("w", below + Vector3i(1, 0, 0), 1):
		return true
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if _has("h", s + d) or _has("f", below + d):
			return true
	return false

func _blocked(p: Dictionary) -> bool:
	var box := box_for(p)
	if box.is_empty():
		return true
	var shape := BoxShape3D.new()
	var sz: Vector3 = box["size"]
	shape.size = Vector3(maxf(sz.x - 0.14, 0.02), maxf(sz.y - 0.14, 0.02), maxf(sz.z - 0.14, 0.02))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = box["xform"]
	for r in get_world_3d().direct_space_state.intersect_shape(q, 16):
		var c: Object = r["collider"]
		if c is HazoPlayer or (c is Node and (c as Node).has_meta(&"structure")) \
				or c.has_method(&"get_library_item_id"):
			return true
	return false

func server_place(peer: int, spec: Dictionary) -> void:
	var pl := Session.get_player(peer) as HazoPlayer
	if pl == null or pl.is_dead():
		return
	var type := StringName(str(spec.get("type", "")))
	if pl.held_id() != type or not PIECES.has(type):
		return
	var p := {"type": type, "slot": spec.get("slot", Vector3i.ZERO),
			"axis": clampi(int(spec.get("axis", 0)), 0, 1), "pos": spec.get("pos", Vector3.ZERO),
			"yaw": float(spec.get("yaw", 0.0)), "hinge": int(spec.get("hinge", 0)) & 3,
			"open": false, "hp": float(PIECES[type]["hp"])}
	if shape_of(type) == "bag":
		p["owner"] = HazoWorldSave.player_name(peer)
	if HazoFires.is_fire(type):
		p.merge(HazoFires.fresh(type))
	elif HazoBench.has_slots(type):
		p.merge(HazoBench.fresh(type))
	var centre: Vector3 = (box_for(p)["xform"] as Transform3D).origin
	if pl.eye_position().distance_to(centre) > SERVER_REACH:
		return
	if not check(p).is_empty():
		return
	if HazoCrafting.remove(pl.inventory, type, 1) <= 0:
		return
	Net.items._push_inventory(pl)
	p["id"] = _next_id
	_next_id += 1
	_add(p)
	Net.broadcast_piece(p)

func server_damage(id: int, amount: float) -> void:
	if not pieces.has(id) or amount <= 0.0:
		return
	var p: Dictionary = pieces[id]
	p["hp"] = float(p["hp"]) - amount
	if float(p["hp"]) <= 0.0:
		if p.get("slots") is Array and Net.items != null:
			var at: Vector3 = p.get("pos", Vector3.ZERO)
			for sl in p["slots"]:
				if not sl.is_empty():
					Net.items.drop_slot(sl, at + Vector3(randf_range(-0.4, 0.4), 0.3, randf_range(-0.4, 0.4)))
			Net.ext_close_all(self, id)
		_remove(id)
		Net.broadcast_piece_gone(id)

func server_toggle_door(peer: int, id: int) -> void:
	var pl := Session.get_player(peer) as HazoPlayer
	if pl == null or pl.is_dead() or not pieces.has(id):
		return
	var p: Dictionary = pieces[id]
	if shape_of(p["type"]) != "door":
		return
	if pl.global_position.distance_to((box_for(p)["xform"] as Transform3D).origin) > DOOR_REACH + 1.5:
		return
	p["open"] = not bool(p["open"])
	_show(p)
	Net.broadcast_piece(p)

func near_station(at: Vector3) -> bool:
	return station_speed(at) > 0.0

func station_speed(at: Vector3) -> float:
	var best := 0.0
	for p in pieces.values():
		var st: Dictionary = HazoItems.def(p["type"]).get("station", {})
		if not st.is_empty() and p.has("pos") \
				and (p["pos"] as Vector3).distance_to(at) <= HazoCrafting.STATION_REACH:
			best = maxf(best, float(st.get("speed", 1.0)))
	return best

func station_tier(id: int) -> int:
	if not pieces.has(id):
		return 0
	var st: Dictionary = HazoItems.def(pieces[id]["type"]).get("station", {})
	return 0 if st.is_empty() else int(st.get("tier", 1))

func station_in_reach(id: int, at: Vector3) -> bool:
	if not pieces.has(id) or not pieces[id].has("pos"):
		return false
	return not HazoItems.def(pieces[id]["type"]).get("station", {}).is_empty() \
			and (pieces[id]["pos"] as Vector3).distance_to(at) <= HazoCrafting.STATION_REACH

func server_open_fire(peer: int, id: int) -> void:
	var pl := Session.get_player(peer) as HazoPlayer
	if pl == null or pl.is_dead() or not pieces.has(id) or not has_container(pieces[id]["type"]):
		return
	if not ext_reach(id, pl):
		return
	Net.ext_open(peer, self, id)

func ext_slots(id: Variant) -> Array:
	return pieces[id]["slots"] if pieces.has(id) and pieces[id].get("slots") is Array else []

func ext_reach(id: Variant, pl: HazoPlayer) -> bool:
	if not pieces.has(id) or pl.is_dead():
		return false
	var centre: Vector3 = (box_for(pieces[id])["xform"] as Transform3D).origin
	return pl.global_position.distance_to(centre) <= DOOR_REACH + 1.7

func ext_accepts(id: Variant, i: int, item: StringName) -> bool:
	return pieces.has(id) and container_accepts(pieces[id]["type"], i, item)

static func has_container(type: StringName) -> bool:
	return HazoFires.is_fire(type) or HazoBench.has_slots(type)

static func container_accepts(type: StringName, i: int, item: StringName) -> bool:
	if HazoFires.is_fire(type):
		return HazoFires.accepts(type, i, item)
	return HazoBench.accepts(type, i, item)

static func container_hints(type: StringName) -> Array:
	return HazoFires.hints(type) if HazoFires.is_fire(type) else HazoBench.hints(type)

static func container_ghosts(type: StringName) -> Array:
	return [] if HazoFires.is_fire(type) else HazoBench.ghosts(type)

func ext_changed(id: Variant) -> void:
	if pieces.has(id):
		Net.broadcast_piece(pieces[id])
		_show(pieces[id])
		piece_changed.emit(int(id))

func server_spark(body: Object) -> bool:
	if not (body is Node and (body as Node).has_meta(&"structure")):
		return false
	var id := int((body as Node).get_meta(&"structure"))
	if not pieces.has(id) or not HazoFires.is_fire(pieces[id]["type"]):
		return false
	if not HazoFires.light(pieces[id]):
		return false
	ext_changed(id)
	return true

var _fire_tick := 0.0

func _tick_fires(delta: float) -> void:
	_fire_tick += delta
	if _fire_tick < 0.5:
		return
	var dt := _fire_tick
	_fire_tick = 0.0
	for p in pieces.values():
		if HazoFires.is_fire(p["type"]) and bool(p.get("lit", false)):
			if HazoFires.tick(p, dt):
				ext_changed(p["id"])

func state() -> Array:
	return pieces.values()

func bags_of(owner_name: String) -> Array:
	var out := []
	if owner_name.is_empty():
		return out
	for p in pieces.values():
		if shape_of(p["type"]) == "bag" and str(p.get("owner", "")) == owner_name:
			out.append(p)
	out.sort_custom(func(a, b): return int(a["id"]) > int(b["id"]))
	return out

func on_piece(p: Dictionary) -> void:
	p["type"] = HazoItems.RENAMED.get(p["type"], p["type"])
	if not PIECES.has(p["type"]):
		return
	if pieces.has(int(p["id"])):
		pieces[int(p["id"])] = p
		_show(p)
	else:
		_add(p)
	piece_changed.emit(int(p["id"]))

func on_piece_gone(id: int) -> void:
	_remove(id)

func on_state(list: Array) -> void:
	for p in list:
		on_piece(p)

func _add(p: Dictionary) -> void:
	var id := int(p["id"])
	if HazoFires.is_fire(p.get("type", &"")):
		HazoFires.pad(p)
	elif HazoBench.has_slots(p.get("type", &"")):
		HazoBench.pad(p)
	pieces[id] = p
	_next_id = maxi(_next_id, id + 1)
	for k in keys_for(p):
		_slots[k] = id
	_show(p)

func _remove(id: int) -> void:
	if not pieces.has(id):
		return
	for k in keys_for(pieces[id]):
		_slots.erase(k)
	pieces.erase(id)
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)
	if door_target == id:
		door_target = -1
		door_target_changed.emit()

func _show(p: Dictionary) -> void:
	var id := int(p["id"])
	var box := box_for(p)
	if box.is_empty():
		return
	var xf: Transform3D = box["xform"]
	var size: Vector3 = box["size"]
	var root: Node3D = _nodes.get(id)
	if root == null:
		root = Node3D.new()
		add_child(root)
		_nodes[id] = root
		var body := StaticBody3D.new()
		body.name = "Body"
		body.set_meta(&"structure", id)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = _piece_mesh(p["type"], size)
		body.add_child(mi)
		root.add_child(body)
		if HazoFires.is_fire(p["type"]):
			body.add_child(_flame(p["type"], size))
	var body := root.get_node("Body") as StaticBody3D
	var flame := body.get_node_or_null(^"Flame") as Node3D
	if flame != null:
		flame.visible = bool(p.get("lit", false)) and not Net.dedicated
	if shape_of(p["type"]) == "door":
		var along := Vector3.RIGHT if int(p["axis"]) == 0 else Vector3.BACK
		var half := 0.48
		var side := -1.0 if (int(p["hinge"]) & 1) == 0 else 1.0
		var hinge := xf.origin + along * half * side
		root.transform = Transform3D(Basis(), hinge)
		var swing := 0.0
		if bool(p["open"]):
			swing = deg_to_rad(90.0) * (1.0 if (int(p["hinge"]) & 2) == 0 else -1.0) * -side
			root.position -= along * side * OPEN_DOOR_INSET
		root.basis = Basis(Vector3.UP, swing)
		body.position = xf.origin - hinge
	else:
		root.transform = xf
		body.position = Vector3.ZERO

static var _mesh_cache := {}

static func _flame(type: StringName, size: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Flame"
	root.visible = false
	var base := Vector3(0, -size.y * 0.5 + 0.08, 0)
	if type != &"campfire":
		base = Vector3(0, -size.y * 0.5 + 0.18, size.z * 0.5 + 0.02)
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.7
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.1 if type == &"campfire" else 0.06
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.55
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.35, 0.95))
	grad.set_color(1, Color(0.9, 0.25, 0.05, 0.0))
	p.color_ramp = grad
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.22) if type == &"campfire" else Vector2(0.1, 0.14)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	quad.material = m
	p.mesh = quad
	p.position = base
	root.add_child(p)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 1.6 if type == &"campfire" else 0.9
	light.omni_range = 7.0 if type == &"campfire" else 4.0
	light.position = base + Vector3.UP * 0.35
	light.shadow_enabled = false
	root.add_child(light)
	return root

static func _piece_mesh(type: StringName, size: Vector3) -> Mesh:
	var key := "%s|%s" % [type, size]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var col := HazoItems.C_WOOD
	var item_parts: Array = HazoItems.def(type).get("parts", [])
	if not item_parts.is_empty():
		col = item_parts[0].get("color", col)
	var parts := [{"shape": "box", "size": size, "color": col}]
	match shape_of(type):
		"station" when type == &"crude_workstation":
			parts = [{"shape": "box", "size": Vector3(1.0, 0.12, 0.62), "at": Vector3(0, 0.33, 0),
					"color": HazoItems.C_WOOD},
				{"shape": "box", "size": Vector3(0.9, 0.66, 0.5), "at": Vector3(0, -0.06, 0),
					"color": HazoItems.C_STONE_DARK}]
		"station", "fire":
			parts = item_parts
		"bag":
			parts = [{"shape": "box", "size": size, "color": col},
				{"shape": "box", "size": Vector3(0.7, 0.18, 0.4), "at": Vector3(0, 0.02, -0.7),
					"color": HazoItems.C_STRING}]
	var m := HazoItemModels.build(parts)
	_mesh_cache[key] = m
	return m

func aim_spec(type: StringName, cam: Camera3D, me: HazoPlayer) -> Dictionary:
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * REACH)
	q.exclude = [me.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var pt: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	match shape_of(type):
		"foundation", "block":
			var c := Vector3i((pt + n * 0.02).floor())
			var hc: Object = hit["collider"]
			if not (hc is Node and (hc as Node).has_meta(&"structure")) and (n.y > 0.5 \
					or shape_of(type) == "foundation"):
				var g := pt.y
				c.y = floori(g + 0.05)
			return {"type": type, "slot": c}
		"wall", "door":
			var on_wall := _wall_on_wall(type, hit)
			if not on_wall.is_empty():
				return on_wall
			var c := Vector3i((pt + n * 0.02).floor())
			var f := pt - Vector3(c)
			var edges := [[f.z, Vector3i(c.x, c.y, c.z), 0], [1.0 - f.z, Vector3i(c.x, c.y, c.z + 1), 0],
					[f.x, Vector3i(c.x, c.y, c.z), 1], [1.0 - f.x, Vector3i(c.x + 1, c.y, c.z), 1]]
			edges.sort_custom(func(a, b): return a[0] < b[0])
			return {"type": type, "slot": edges[0][1], "axis": edges[0][2], "hinge": rotate_steps & 3}
		"ceiling":
			var col: Vector3
			var y: int
			if n.y > 0.7:
				y = roundi(pt.y)
				col = pt + flat * 0.5
			else:
				col = pt + n * 0.5
				y = floori(pt.y) + 1
			return {"type": type, "slot": Vector3i(floori(col.x), y, floori(col.z))}
		"station", "fire", "bag":
			if n.y < 0.7:
				return {}
			var yaw := atan2(-flat.x, -flat.z) + PI + rotate_steps * PI * 0.5
			return {"type": type, "pos": pt, "yaw": snappedf(yaw, PI * 0.5)}
	return {}

func _wall_on_wall(type: StringName, hit: Dictionary) -> Dictionary:
	var hc: Object = hit["collider"]
	if not (hc is Node and (hc as Node).has_meta(&"structure")):
		return {}
	var wp: Dictionary = pieces.get(int((hc as Node).get_meta(&"structure")), {})
	if wp.is_empty() or shape_of(wp["type"]) not in ["wall", "door"]:
		return {}
	var axis := int(wp["axis"])
	var s: Vector3i = wp["slot"]
	var along := Vector3(1, 0, 0) if axis == 0 else Vector3(0, 0, 1)
	var n: Vector3 = hit["normal"]
	var spec := {"type": type, "axis": axis, "hinge": rotate_steps & 3}
	if absf(n.dot(along)) > 0.7:
		var step := 1 if n.dot(along) > 0.0 else -1
		spec["slot"] = s + (Vector3i(step, 0, 0) if axis == 0 else Vector3i(0, 0, step))
		return spec
	var up := s
	for i in 6:
		if not _has("w", up, axis):
			break
		up += Vector3i.UP
	spec["slot"] = up
	return spec

func show_ghost(spec: Dictionary) -> void:
	ghost_spec = spec
	if spec.is_empty():
		if _ghost != null:
			_ghost.visible = false
		return
	if _ghost == null:
		_ghost = MeshInstance3D.new()
		_ghost.mesh = BoxMesh.new()
		_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghost_ok = _ghost_mat(Color(0.45, 1.0, 0.5, 0.35))
		_ghost_bad = _ghost_mat(Color(1.0, 0.35, 0.3, 0.35))
		add_child(_ghost)
	var p := spec.duplicate()
	p["open"] = false
	var box := box_for(p)
	if box.is_empty():
		_ghost.visible = false
		return
	_ghost.visible = true
	(_ghost.mesh as BoxMesh).size = (box["size"] as Vector3) * 1.01
	_ghost.global_transform = box["xform"]
	var ok := check(p).is_empty()
	_ghost.material_override = _ghost_ok if ok else _ghost_bad
	ghost_spec["ok"] = ok

static func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	return m

func _process(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		_tick_fires(delta)
	if Net.dedicated:
		return
	var cam := get_viewport().get_camera_3d()
	var me := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	var found := -1
	var station := -1
	if cam != null and me != null and not me.is_dead() \
			and (Net.items == null or Net.items.target.is_empty()):
		var from := cam.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_transform.basis.z * DOOR_REACH)
		q.exclude = [me.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit["collider"] is Node \
				and (hit["collider"] as Node).has_meta(&"structure"):
			var id := int((hit["collider"] as Node).get_meta(&"structure"))
			if pieces.has(id) and shape_of(pieces[id]["type"]) == "door":
				found = id
			elif pieces.has(id) and has_container(pieces[id]["type"]):
				station = id
	if found != door_target:
		door_target = found
		door_target_changed.emit()
	if station != station_target:
		station_target = station
		door_target_changed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and door_target >= 0 and not Chat.typing:
		Net.toggle_door(door_target)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"interact") and station_target >= 0 and not Chat.typing:
		if pieces.has(station_target) and HazoBench.tier(pieces[station_target]["type"]) <= 0:
			fire_opened.emit(station_target)
		else:
			station_opened.emit(station_target)
		get_viewport().set_input_as_handled()
