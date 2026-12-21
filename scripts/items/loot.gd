class_name HazoLoot
extends Node3D

const RESPAWN := 1200.0
const VISIBLE := 140.0
const STEP := 42.0
const CHANCE := {HazoRoads.Paint.PAVED: 0.5, HazoRoads.Paint.DIRT: 0.3}
const REACH := 2.8
const SERVER_REACH := 4.5
const BARREL_HP := 30.0

const TYPES := {
	&"barrel": {"name": "Barrel", "weight": 5, "size": Vector3(0.6, 0.9, 0.6), "rolls": [2, 3],
		"table": {&"assorted_metals": [5, 1, 3], &"rusty_parts": [4, 1, 3], &"scrap_sheet": [3, 1, 2],
			&"nails": [3, 3, 8], &"pipe": [2, 1, 2], &"rope": [2, 1, 1], &"gear": [1, 1, 1]}},
	&"crate": {"name": "Crate", "weight": 3, "size": Vector3(0.9, 0.65, 0.65), "rolls": [3, 4],
		"table": {&"scrap_sheet": [3, 1, 3], &"pipe": [3, 1, 2], &"gear": [3, 1, 2],
			&"blade": [2, 1, 1], &"electrical_component": [2, 1, 2], &"battery": [2, 1, 3],
			&"rope": [2, 1, 2], &"nails": [2, 4, 10], &"blower": [1, 1, 1], &"screwdriver": [1, 1, 1]}},
	&"box": {"name": "Box", "weight": 2, "size": Vector3(0.55, 0.35, 0.4), "rolls": [2, 3],
		"table": {&"electrical_component": [3, 1, 2], &"battery": [3, 1, 4], &"nails": [3, 3, 8],
			&"gear": [2, 1, 1], &"rope": [2, 1, 1], &"screwdriver": [1, 1, 1]}},
}
const SPECIFIC := {
	&"industrial": {&"gear": [4, 1, 3], &"pipe": [4, 1, 3], &"rusty_parts": [3, 2, 4],
		&"scrap_sheet": [3, 2, 4], &"assorted_metals": [3, 2, 4], &"motor": [1, 1, 1],
		&"blower": [2, 1, 1], &"coke": [3, 3, 8], &"screwdriver": [2, 1, 1], &"filer": [1, 1, 1],
		&"rubber": [3, 1, 3], &"duck_tape": [2, 1, 1], &"screws": [3, 3, 8], &"spring": [3, 1, 2],
		&"old_bulb": [1, 1, 1], &"crude_oil": [3, 1, 3], &"gunpowder": [2, 1, 3],
		&"welding_mask": [1, 1, 1], &"metalworking_apron": [1, 1, 1], &"smithing_gloves": [2, 1, 1]},
	&"chemical": {&"battery": [4, 1, 3], &"pipe": [3, 1, 2], &"crucible": [2, 1, 1],
		&"assorted_metals": [2, 1, 3], &"cup": [2, 1, 2], &"sulfur": [4, 2, 5],
		&"sulfur_powder": [2, 1, 3], &"gunpowder": [2, 1, 2]},
	&"electrical": {&"electrical_component": [5, 1, 3], &"battery": [4, 2, 5], &"motor": [2, 1, 1],
		&"assorted_metals": [2, 1, 3], &"wires": [5, 1, 3], &"electric_parts": [4, 1, 2],
		&"circuitry": [3, 1, 2], &"resistor": [3, 1, 3], &"capacitor": [3, 1, 3], &"diode": [3, 1, 3],
		&"inductor": [2, 1, 2], &"fuse": [3, 1, 3], &"transformer": [2, 1, 1], &"old_bulb": [2, 1, 2]},
	&"residential": {&"rope": [3, 1, 2], &"nails": [3, 4, 10], &"cup": [3, 1, 2], &"bowl": [3, 1, 2],
		&"string": [3, 2, 5], &"sack": [1, 1, 1], &"knife": [1, 1, 1]},
	&"valuable": {&"refit_battery": [2, 1, 1], &"motor": [2, 1, 1], &"blade": [3, 1, 1],
		&"quartz_shard": [3, 1, 3], &"electrical_component": [3, 1, 2]},
	&"military": {&"blade": [3, 1, 1], &"arrow": [4, 4, 10], &"heavy_arrow": [2, 2, 5],
		&"rope": [2, 1, 2], &"salvage_machete": [1, 1, 1], &"crossbow": [1, 1, 1],
		&"military_vest": [2, 1, 1], &"war_helmet": [1, 1, 1], &"press_vest": [1, 1, 1],
		&"police_hat": [2, 1, 1], &"cargo_pants": [2, 1, 1], &"fingerless_gloves": [1, 1, 1]},
	&"medical": {&"string": [4, 2, 6], &"weave_patch": [3, 1, 2], &"fresh_water": [3, 1, 2],
		&"berries": [2, 2, 5]},
	&"automotive": {&"alternator": [2, 1, 1], &"fuel_can": [3, 1, 1], &"small_engine": [1, 1, 1],
		&"rubber": [3, 1, 3], &"screws": [3, 3, 8], &"spring": [2, 1, 2], &"pipe": [2, 1, 2],
		&"battery": [3, 1, 3], &"crude_oil": [2, 1, 2], &"wires": [2, 1, 2], &"scrap_sheet": [2, 1, 3],
		&"fingerless_gloves": [2, 1, 1], &"racing_suit": [1, 1, 1], &"mechanic_suit": [2, 1, 1],
		&"racing_helmet": [1, 1, 1]},
}
static func kind_of(site: Dictionary) -> StringName:
	return SPECIFIC.keys()[int(site.get("kind_roll", 0)) % SPECIFIC.size()]

const SLOTS := 6

var biomes: HazoBiomes
var spots := {}
var gone := {}
var contents := {}
var _hp := {}
var target := ""
var _nodes := {}
var _tick := 0.0
var _vis_tick := 0.0

func _ready() -> void:
	Net.register_loot(self)
	if biomes != null and biomes.roads != null:
		_place(biomes.roads)
	for key in spots:
		_make(spots[key])

func _exit_tree() -> void:
	Net.register_loot(null)

func _place(roads: HazoRoads) -> void:
	var weights := {}
	for t in TYPES:
		weights[t] = float(TYPES[t]["weight"])
	for ri in roads.routes.size():
		var r: Dictionary = roads.routes[ri]
		var pts: PackedVector3Array = r["points"]
		var chance := float(CHANCE.get(int(r["paint"]), 0.0))
		var half := HazoRoads.PAVED_HALF if int(r["paint"]) == HazoRoads.Paint.PAVED else HazoRoads.DIRT_HALF
		var walked := 0.0
		var next := STEP * 0.5
		var step_i := 0
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var b := pts[i]
			var seg := Vector2(b.x - a.x, b.z - a.z)
			var l := seg.length()
			while next <= walked + l and l > 0.01:
				var f := (next - walked) / l
				var at := Vector2(lerpf(a.x, b.x, f), lerpf(a.z, b.z, f))
				var rng := RandomNumberGenerator.new()
				rng.seed = hash([biomes.seed, ri, step_i])
				step_i += 1
				next += STEP
				if rng.randf() >= chance:
					continue
				_cluster(rng, at, seg / l, half, weights, "l%d_%d" % [ri, step_i])
			walked += l
	for si in roads.sites.size():
		var site: Dictionary = roads.sites[si]
		var t: Dictionary = HazoRoads.TIERS[int(site["tier"])]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([biomes.seed, "site", si])
		var n := rng.randi_range(int(t["loot"][0]), int(t["loot"][1]))
		var c: Vector3 = site["pos"]
		var marks := HazoMonumentSites.loot_spots(biomes, si)
		if not marks.is_empty():
			var mrng := RandomNumberGenerator.new()
			mrng.seed = hash([biomes.seed, "site_marks", si])
			for i in range(marks.size() - 1, 0, -1):
				var j := mrng.randi_range(0, i)
				var tmp: Array = marks[i]
				marks[i] = marks[j]
				marks[j] = tmp
			n = mini(n, marks.size())
		for k in n:
			var pos: Vector3
			if not marks.is_empty():
				var m: Vector3 = marks[k][0]
				var a := rng.randf() * TAU
				var d := sqrt(rng.randf()) * float(marks[k][1])
				var p := Vector2(m.x + cos(a) * d, m.z + sin(a) * d)
				pos = Vector3(p.x, maxf(m.y, biomes.column(p.x, p.y).x), p.y)
			else:
				var a := rng.randf() * TAU
				var d := sqrt(rng.randf()) * float(site["radius"]) * 0.8
				var p := Vector2(c.x + cos(a) * d, c.z + sin(a) * d)
				pos = Vector3(p.x, biomes.column(p.x, p.y).x, p.y)
			var key := "s%d_%d" % [si, k]
			var spot := {"key": key, "type": _pick(rng, weights), "pos": pos,
					"yaw": rng.randf() * TAU}
			if rng.randf() < float(t["specific"]):
				spot["type"] = &"crate"
				spot["kind"] = kind_of(site)
			spots[key] = spot

func _cluster(rng: RandomNumberGenerator, at: Vector2, along: Vector2, half: float,
		weights: Dictionary, key: String) -> void:
	var side := Vector2(-along.y, along.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var base := at + side * (half + rng.randf_range(1.6, 3.0))
	var n := 1 + int(rng.randf() < 0.5) + int(rng.randf() < 0.25)
	for k in n:
		var p := base + along * (k * 1.1) + side * rng.randf_range(-0.2, 0.4)
		var c := biomes.column(p.x, p.y)
		if c.x < biomes.sea_level + 0.3:
			continue
		var t := _pick(rng, weights)
		spots["%s_%d" % [key, k]] = {"key": "%s_%d" % [key, k], "type": t,
				"pos": Vector3(p.x, c.x, p.y), "yaw": rng.randf() * TAU}

static func _pick(rng: RandomNumberGenerator, weights: Dictionary) -> StringName:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r := rng.randf() * total
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return weights.keys()[0]

static func roll(type: StringName, rng: RandomNumberGenerator, kind: StringName = &"") -> Array:
	var t: Dictionary = TYPES[type]
	var table: Dictionary = SPECIFIC[kind] if SPECIFIC.has(kind) else t["table"]
	var weights := {}
	for id in table:
		weights[id] = float(table[id][0])
	var out := []
	var rolls := rng.randi_range(int(t["rolls"][0]), int(t["rolls"][1]))
	for _i in rolls:
		var id := _pick(rng, weights)
		var n := rng.randi_range(int(table[id][1]), int(table[id][2]))
		var merged := false
		for s in out:
			if s["id"] == id:
				s["n"] = int(s["n"]) + n
				merged = true
		if not merged:
			out.append({"id": id, "n": n})
	return out

func server_hit(key: String, dmg: float, point: Vector3, normal: Vector3) -> void:
	if not spots.has(key) or gone.has(key) or spots[key]["type"] != &"barrel":
		return
	Net.hit_fx(point, normal, "steel")
	var hp := float(_hp.get(key, BARREL_HP)) - maxf(dmg, 4.0)
	if hp > 0.0:
		_hp[key] = hp
		return
	_hp.erase(key)
	var at: Vector3 = spots[key]["pos"] + Vector3.UP * 0.4
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if Net.items != null:
		for s in roll(&"barrel", rng):
			Net.items.drop_at(s["id"], int(s["n"]), at + Vector3(rng.randf_range(-0.5, 0.5), 0,
					rng.randf_range(-0.5, 0.5)))
	_set_gone(key)

func server_open(peer: int, key: String) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead() or not spots.has(key) or gone.has(key) \
			or spots[key]["type"] == &"barrel":
		return
	if not ext_reach(key, p):
		return
	if not contents.has(key):
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var slots := roll(spots[key]["type"], rng, spots[key].get("kind", &""))
		while slots.size() < SLOTS:
			slots.append({})
		contents[key] = slots
	Net.ext_open(peer, self, key)
	Net.send_loot(key, HazoInventory._pack(contents[key]))
	if peer == multiplayer.get_unique_id() and HazoInventoryHud.current != null:
		HazoInventoryHud.current.loot_updated(key, contents[key])

func ext_slots(key: Variant) -> Array:
	return contents.get(key, [])

func ext_reach(key: Variant, p: HazoPlayer) -> bool:
	return spots.has(key) and not gone.has(key) \
			and p.global_position.distance_to(spots[key]["pos"]) <= SERVER_REACH

func ext_accepts(_key: Variant, _i: int, _item: StringName) -> bool:
	return false

func ext_changed(key: Variant) -> void:
	if not contents.has(key):
		return
	if HazoBodies._empty(contents[key]):
		_set_gone(str(key))
	else:
		Net.send_loot(str(key), HazoInventory._pack(contents[key]))

func _set_gone(key: String) -> void:
	gone[key] = RESPAWN
	contents.erase(key)
	Net.ext_close_all(self, key)
	_show(key)
	Net.send_loot_gone(key, true)

func _process(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		_tick += delta
		if _tick >= 1.0:
			_age(_tick)
			_tick = 0.0
	if Net.dedicated:
		return
	_vis_tick += delta
	if _vis_tick >= 0.5:
		_vis_tick = 0.0
		_cull()
	_aim()

func _age(dt: float) -> void:
	for key in gone.keys():
		gone[key] = float(gone[key]) - dt
		if float(gone[key]) <= 0.0:
			gone.erase(key)
			_show(key)
			Net.send_loot_gone(key, false)

func to_save() -> Dictionary:
	return {"gone": gone.duplicate()}

func from_save(d: Dictionary) -> void:
	var g: Variant = d.get("gone")
	if g is Dictionary:
		for key in g:
			if spots.has(str(key)):
				gone[str(key)] = float(g[key])
				_show(str(key))

func on_gone(key: String, is_gone: bool) -> void:
	if is_gone:
		gone[key] = RESPAWN
		contents.erase(key)
	else:
		gone.erase(key)
	_show(key)

func on_contents(key: String, wire: Array) -> void:
	contents[key] = HazoInventory._unpack(wire)
	var hud := HazoInventoryHud.current
	if hud != null:
		hud.loot_updated(key, contents[key])

func on_state(list: Array) -> void:
	for key in list:
		on_gone(str(key), true)

func state() -> Array:
	return gone.keys()

const PROPS := {
	&"barrel": [{"mesh": "res://assets/packs/loot_props/barrel_rust.res", "scale": 0.82},
		{"mesh": "res://assets/packs/loot_props/barrel_oil.res", "scale": 0.92}],
	&"crate": [{"mesh": "res://assets/packs/loot_props/crate_wood.res", "scale": 0.95},
		{"mesh": "res://assets/packs/loot_props/crate_army.res", "scale": 1.35}],
	&"box": [{"mesh": "res://assets/packs/loot_props/box_cardboard.res", "scale": 0.62},
		{"mesh": "res://assets/packs/loot_props/box_cardboard_stack.res", "scale": 0.55}],
}

static func prop_of(s: Dictionary) -> Dictionary:
	var vs: Array = PROPS.get(s["type"], [])
	if not vs.is_empty():
		var v: Dictionary = vs[absi(hash(s["key"])) % vs.size()]
		var m := load(v["mesh"]) as Mesh if ResourceLoader.exists(v["mesh"]) else null
		if m != null:
			var k := float(v["scale"])
			return {"mesh": m, "scale": k, "size": m.get_aabb().size * k, "bottom": m.get_aabb().position.y * k}
	var size: Vector3 = TYPES[s["type"]]["size"]
	return {"mesh": _mesh(s["type"]), "scale": 1.0, "size": size, "bottom": -size.y * 0.5}

func _make(s: Dictionary) -> void:
	var root: Node3D = HazoLootBarrel.new() if s["type"] == &"barrel" else Node3D.new()
	root.name = s["key"]
	root.position = s["pos"]
	root.rotation.y = float(s["yaw"])
	var look := prop_of(s)
	var size: Vector3 = look["size"]
	var body := StaticBody3D.new()
	body.set_meta(&"loot", s["key"])
	var cs := CollisionShape3D.new()
	if s["type"] == &"barrel":
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(size.x, size.z) * 0.5
		cyl.height = size.y
		cs.shape = cyl
		root.add_to_group(HazoUse.TARGET_GROUP)
	else:
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
	cs.position = Vector3.UP * size.y * 0.5
	body.add_child(cs)
	root.add_child(body)
	if not Net.dedicated:
		var mi := MeshInstance3D.new()
		mi.mesh = look["mesh"]
		mi.scale = Vector3.ONE * float(look["scale"])
		mi.position = Vector3.UP * -float(look["bottom"])
		mi.visibility_range_end = VISIBLE
		root.add_child(mi)
	add_child(root)
	_nodes[s["key"]] = root

func _show(key: String) -> void:
	var n: Node3D = _nodes.get(key)
	if n == null:
		return
	var here := not gone.has(key)
	n.visible = here
	for c in n.get_children():
		if c is StaticBody3D:
			(c as StaticBody3D).process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED
			for cs in c.get_children():
				(cs as CollisionShape3D).disabled = not here

func _cull() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	for key in _nodes:
		var n: Node3D = _nodes[key]
		var near := (spots[key]["pos"] as Vector3).distance_to(at) < VISIBLE + 20.0
		n.visible = near and not gone.has(key)

static var _meshes := {}

static func _mesh(type: StringName) -> Mesh:
	if _meshes.has(type):
		return _meshes[type]
	var size: Vector3 = TYPES[type]["size"]
	var parts := []
	match type:
		&"barrel":
			parts = [{"shape": "cyl", "r": size.x * 0.5, "h": size.y, "color": HazoScrap.C_RUST},
				{"shape": "ring", "r": size.x * 0.5, "t": 0.03, "at": Vector3(0, size.y * 0.3, 0), "color": HazoScrap.C_SCRAP},
				{"shape": "ring", "r": size.x * 0.5, "t": 0.03, "at": Vector3(0, -size.y * 0.3, 0), "color": HazoScrap.C_SCRAP},
				{"shape": "cyl", "r": size.x * 0.42, "h": 0.01, "at": Vector3(0, size.y * 0.5, 0), "color": HazoScrap.C_RUST * 0.8}]
		&"crate":
			parts = [{"shape": "box", "size": size * 0.96, "color": HazoItems.C_WOOD},
				{"shape": "box", "size": Vector3(size.x, 0.06, size.z), "at": Vector3(0, size.y * 0.32, 0), "color": HazoItems.C_WOOD_DARK},
				{"shape": "box", "size": Vector3(size.x, 0.06, size.z), "at": Vector3(0, -size.y * 0.32, 0), "color": HazoItems.C_WOOD_DARK},
				{"shape": "box", "size": Vector3(0.06, size.y, size.z), "at": Vector3(size.x * 0.46, 0, 0), "color": HazoItems.C_WOOD_DARK},
				{"shape": "box", "size": Vector3(0.06, size.y, size.z), "at": Vector3(-size.x * 0.46, 0, 0), "color": HazoItems.C_WOOD_DARK}]
		_:
			parts = [{"shape": "box", "size": size * 0.96, "color": HazoScrap.C_SCRAP * 0.7},
				{"shape": "box", "size": Vector3(size.x, 0.05, size.z), "at": Vector3(0, size.y * 0.45, 0), "color": HazoScrap.C_HAZARD},
				{"shape": "box", "size": Vector3(0.12, 0.04, 0.03), "at": Vector3(0, size.y * 0.5, size.z * 0.5), "color": HazoScrap.C_DARK}]
	var m := HazoItemModels.build(parts)
	_meshes[type] = m
	return m

func _aim() -> void:
	var found := ""
	var cam := get_viewport().get_camera_3d()
	var me := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer \
			if multiplayer.multiplayer_peer != null else null
	if cam != null and me != null and not me.is_dead():
		var from := cam.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_transform.basis.z * REACH)
		q.exclude = [me.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit["collider"] is Node and (hit["collider"] as Node).has_meta(&"loot"):
			var key := str((hit["collider"] as Node).get_meta(&"loot"))
			if spots.has(key) and spots[key]["type"] != &"barrel" and not gone.has(key):
				found = key
	target = found

func target_name() -> String:
	return str(TYPES[spots[target]["type"]]["name"]) if spots.has(target) else ""

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact") or target.is_empty() or Chat.typing:
		return
	if Net.items != null and not Net.items.target.is_empty():
		return
	var hud := HazoInventoryHud.current
	if hud != null:
		hud.open_external("loot", target, contents.get(target, []), target_name())
		get_viewport().set_input_as_handled()
