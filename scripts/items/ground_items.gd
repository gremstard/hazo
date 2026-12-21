class_name HazoGroundItems
extends Node3D

const CELL := 24.0
const CANDIDATES := 4
const DRAW_CELLS := 4
const PICK_REACH := 2.6
const PICK_SERVER_REACH := 4.0

const ZONE_ITEMS := {
	HazoBiomes.Zone.GRASS_CORE: [0.65, {&"twig": 4, &"branch": 3, &"rock": 1, &"pebble": 2}],
	HazoBiomes.Zone.GRASS_MID: [0.50, {&"twig": 4, &"branch": 2, &"rock": 1, &"pebble": 2}],
	HazoBiomes.Zone.GRASS_EDGE: [0.40, {&"twig": 3, &"branch": 1, &"rock": 2, &"pebble": 3}],
	HazoBiomes.Zone.COASTAL_SHORE: [0.45, {&"pebble": 5, &"rock": 2, &"twig": 2}],
	HazoBiomes.Zone.COASTAL_MID: [0.40, {&"pebble": 3, &"rock": 2, &"twig": 2}],
	HazoBiomes.Zone.COASTAL_INLAND: [0.45, {&"pebble": 2, &"rock": 2, &"twig": 3, &"branch": 1}],
	HazoBiomes.Zone.DESERT_NATURAL: [0.35, {&"pebble": 2, &"rock": 3, &"twig": 2}],
	HazoBiomes.Zone.DESERT_DUNES: [0.15, {&"pebble": 1, &"twig": 1}],
	HazoBiomes.Zone.MOUNTAINS: [0.50, {&"rock": 4, &"pebble": 3, &"twig": 2}],
	HazoBiomes.Zone.SNOW_GRASS: [0.45, {&"twig": 3, &"branch": 2, &"rock": 1, &"pebble": 1}],
	HazoBiomes.Zone.SNOW_COAST: [0.35, {&"pebble": 3, &"rock": 2, &"twig": 1}],
	HazoBiomes.Zone.SNOW_DESERT: [0.30, {&"pebble": 2, &"rock": 2, &"twig": 1}],
}
const PEBBLE_ABOVE_WATER := 3.5

const PLANT_CANDIDATES := 12
const PLANT_FIRST := 100
const PLANT_ZONES := {
	HazoBiomes.Zone.GRASS_EDGE: 0.50, HazoBiomes.Zone.GRASS_MID: 0.45,
	HazoBiomes.Zone.GRASS_CORE: 0.12, HazoBiomes.Zone.COASTAL_INLAND: 0.45,
	HazoBiomes.Zone.COASTAL_MID: 0.35, HazoBiomes.Zone.DESERT_NATURAL: 0.12,
	HazoBiomes.Zone.SNOW_GRASS: 0.10,
}
const HARVEST := {&"yellow_grass": [&"fiber", 4]}

var biomes: HazoBiomes
var terrain: Node3D

var taken := {}
var dropped := {}
var _next_drop := 1

var _cells := {}
var _drop_nodes := {}
var _refresh_t := 0.0
var target := ""
var _highlight: ShaderMaterial
var _idle_glow: ShaderMaterial

signal target_changed(key: String)

func _ready() -> void:
	_highlight = ShaderMaterial.new()
	_highlight.shader = preload("res://shaders/item_highlight.gdshader")
	_idle_glow = ShaderMaterial.new()
	_idle_glow.shader = _highlight.shader
	_idle_glow.set_shader_parameter(&"strength", 0.45)
	_idle_glow.set_shader_parameter(&"pulse_speed", 1.3)
	Net.register_items(self)

func _exit_tree() -> void:
	Net.register_items(null)

func _cell_items(cell: Vector2i) -> Array:
	var out := []
	if biomes.flat:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([biomes.seed, cell.x, cell.y, 9173])
	var half := biomes.map_size * 0.5
	for i in CANDIDATES:
		var x := (float(cell.x) + rng.randf()) * CELL
		var z := (float(cell.y) + rng.randf()) * CELL
		var keep := rng.randf()
		var pick := rng.randf()
		var yaw := rng.randf() * TAU
		if absf(x) > half.x - 2.0 or absf(z) > half.y - 2.0:
			continue
		var hz := biomes.height_and_zone(x, z)
		var table: Array = ZONE_ITEMS.get(int(hz.y), [])
		if table.is_empty() or keep > float(table[0]):
			continue
		if biomes.on_road(x, z):
			continue
		var h: float = hz.x
		if h < biomes.sea_level + 0.15:
			continue
		if absf(biomes.height(x + 1.0, z) - h) + absf(biomes.height(x, z + 1.0) - h) > 1.0:
			continue
		var key := "s:%d:%d:%d" % [cell.x, cell.y, i]
		if taken.has(key):
			continue
		var weights: Dictionary = table[1]
		if h > biomes.sea_level + PEBBLE_ABOVE_WATER and weights.has(&"pebble"):
			weights = weights.duplicate()
			weights.erase(&"pebble")
		if weights.is_empty():
			continue
		out.append({"key": key, "id": _weighted(weights, pick),
				"pos": Vector3(x, h, z), "yaw": yaw, "n": 1})
	for i in PLANT_CANDIDATES:
		var x := (float(cell.x) + rng.randf()) * CELL
		var z := (float(cell.y) + rng.randf()) * CELL
		var keep := rng.randf()
		var yaw := rng.randf() * TAU
		if absf(x) > half.x - 2.0 or absf(z) > half.y - 2.0:
			continue
		var hz := biomes.height_and_zone(x, z)
		if keep > float(PLANT_ZONES.get(int(hz.y), 0.0)):
			continue
		if biomes.on_road(x, z):
			continue
		var h: float = hz.x
		if h < biomes.sea_level + 0.4:
			continue
		var key := "s:%d:%d:%d" % [cell.x, cell.y, PLANT_FIRST + i]
		if taken.has(key):
			continue
		out.append({"key": key, "id": &"yellow_grass", "pos": Vector3(x, h, z),
				"yaw": yaw, "n": 1})
	return out

static func _weighted(weights: Dictionary, r: float) -> StringName:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var acc := 0.0
	for k in weights:
		acc += float(weights[k]) / total
		if r <= acc:
			return k
	return weights.keys().back()

func lookup(key: String) -> Dictionary:
	if key.begins_with("d:"):
		return dropped.get(key, {})
	var p := key.split(":")
	if p.size() != 4 or taken.has(key):
		return {}
	for it in _cell_items(Vector2i(int(p[1]), int(p[2]))):
		if it["key"] == key:
			return it
	return {}

static func in_reach(body: Vector3, pos: Vector3) -> bool:
	var flat := Vector2(body.x - pos.x, body.z - pos.z).length()
	var below := pos.y - body.y
	if below > 0.0:
		return flat <= PICK_SERVER_REACH and below <= SETTLE_DEEP
	return body.distance_to(pos) <= PICK_SERVER_REACH

func server_pickup(peer: int, key: String) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead():
		return
	var it := lookup(key)
	if it.is_empty():
		return
	if not in_reach(p.global_position, it["pos"]):
		return
	if HARVEST.has(it["id"]):
		var h: Array = HARVEST[it["id"]]
		_remove(key)
		Net.broadcast_gone(key)
		if Net.use != null:
			Net.use.give_item(p, h[0], int(h[1]))
		return
	var state := HazoInventory.state_of(it)
	if not state.is_empty():
		var slot := {"id": it["id"], "n": int(it["n"])}
		slot.merge(state)
		if not p.inventory.put(slot):
			return
		_push_inventory(p)
		Net.notify_picked(peer, str(it["id"]), int(it["n"]))
		_remove(key)
		Net.broadcast_gone(key)
		return
	if it.has("c"):
		if not p.inventory.put({"id": it["id"], "n": int(it["n"]),
				"c": HazoInventory._unpack(it["c"])}):
			return
		_push_inventory(p)
		Net.notify_picked(peer, str(it["id"]), int(it["n"]))
		_remove(key)
		Net.broadcast_gone(key)
		return
	var left := p.inventory.add(it["id"], int(it["n"]))
	if left == int(it["n"]):
		return
	_push_inventory(p)
	Net.notify_picked(peer, str(it["id"]), int(it["n"]) - left)
	if left > 0:
		dropped[key]["n"] = left
		Net.broadcast_drop(key, dropped[key])
		return
	_remove(key)
	Net.broadcast_gone(key)

func server_move(peer: int, fc: int, fi: int, tc: int, ti: int, count: int) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead():
		return
	var loot := fc == HazoInventory.EXTERNAL or tc == HazoInventory.EXTERNAL
	if loot and not Net.ext_check(p):
		return
	if _write_note(p, fc, fi, tc, ti) or _pour(p, fc, fi, tc, ti):
		return
	var src := p.inventory.slots(fc)
	var took: Dictionary = src[fi].duplicate() if fi >= 0 and fi < src.size() else {}
	if p.inventory.move(fc, fi, tc, ti, count):
		if loot:
			if fc == HazoInventory.EXTERNAL and fc != tc and not took.is_empty():
				Net.ext_took(p, fi, took)
			Net.ext_changed(p)
		if fc == HazoInventory.Place.GEAR or tc == HazoInventory.Place.GEAR:
			for spilled in p.inventory.fit_to_gear():
				drop_slot(spilled, p.global_position + p.global_transform.basis.z * -0.6)
		_push_inventory(p)

func _write_note(p: HazoPlayer, fc: int, fi: int, tc: int, ti: int) -> bool:
	var fa := p.inventory.slots(fc)
	var ta := p.inventory.slots(tc)
	if fi < 0 or fi >= fa.size() or ti < 0 or ti >= ta.size():
		return false
	var ingot: Dictionary = fa[fi]
	var note: Dictionary = ta[ti]
	var paper: bool = not note.is_empty() and note["id"] == &"paper"
	if ingot.is_empty() or note.is_empty() or ingot["id"] != &"ingot" \
			or not (note["id"] == &"recipe_note" and not note.has("m") \
				or paper and HazoWriting.can_write(p.inventory)):
		return false
	var key := str(ingot.get("m", ""))
	var who := HazoWorldSave.player_name(p.owner_peer)
	if HazoAlloys.common_name(key) != "" \
			or not (Net.alloys.known.get(who, {}) as Dictionary).has(key):
		return false
	if paper:
		var written := {"id": &"recipe_note", "n": 1, "m": key}
		if int(note["n"]) <= 1:
			ta[ti] = written
		else:
			note["n"] = int(note["n"]) - 1
			if not p.inventory.put(written):
				drop_slot(written, p.global_position + p.global_transform.basis.z * -0.6)
	else:
		note["m"] = key
	p.inventory.changed.emit()
	if tc == HazoInventory.EXTERNAL or fc == HazoInventory.EXTERNAL:
		Net.ext_changed(p)
	_push_inventory(p)
	return true

func _pour(p: HazoPlayer, fc: int, fi: int, tc: int, ti: int) -> bool:
	var fa := p.inventory.slots(fc)
	var ta := p.inventory.slots(tc)
	if fi < 0 or fi >= fa.size() or ti < 0 or ti >= ta.size() or (fc == tc and fi == ti):
		return false
	var core: Dictionary = fa[fi]
	var jacket: Dictionary = ta[ti]
	var made := HazoStamping.pour(core, jacket)
	if made.is_empty():
		return false
	core["n"] = int(core["n"]) - 1
	if int(core["n"]) <= 0:
		fa[fi] = {}
	jacket["n"] = int(jacket["n"]) - 1
	if int(jacket["n"]) <= 0:
		ta[ti] = made
	elif not p.inventory.put(made):
		drop_slot(made, p.global_position + p.global_transform.basis.z * -0.6)
	p.inventory.changed.emit()
	if tc == HazoInventory.EXTERNAL or fc == HazoInventory.EXTERNAL:
		Net.ext_changed(p)
	_push_inventory(p)
	Net.hit_fx(p.eye_position() + p.aim_direction() * 0.5, Vector3.UP, "molten")
	return true

func server_write(peer: int, c: int, i: int, text: String) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead() or c > HazoInventory.Place.BAG:
		return
	var a := p.inventory.slots(c)
	var t := HazoWriting.clean_text(text)
	if i < 0 or i >= a.size() or a[i].is_empty() or a[i]["id"] != &"paper" or t == "" \
			or not HazoWriting.can_write(p.inventory):
		return
	var note := {"id": &"note", "n": 1, "t": t}
	if int(a[i]["n"]) <= 1:
		a[i] = note
	else:
		a[i]["n"] = int(a[i]["n"]) - 1
		if not p.inventory.put(note):
			drop_slot(note, p.global_position + p.global_transform.basis.z * -0.6)
	p.inventory.changed.emit()
	_push_inventory(p)

func server_drop(peer: int, c: int, i: int, count: int) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead():
		return
	if c == HazoInventory.EXTERNAL and not Net.ext_check(p):
		return
	var s := p.inventory.take(c, i, count)
	if s.is_empty():
		return
	if c == HazoInventory.EXTERNAL:
		Net.ext_changed(p)
	if c == HazoInventory.Place.GEAR:
		for spilled in p.inventory.fit_to_gear():
			drop_slot(spilled, p.global_position + p.global_transform.basis.z * -0.6)
	_push_inventory(p)
	var ahead := p.global_position + p.global_transform.basis.z * -0.9
	toss(s["id"], int(s["n"]), ahead, s.get("c", []), HazoInventory.state_of(s))

func server_remove(key: String) -> void:
	_remove(key)
	Net.broadcast_gone(key)

func _on_ground(pos: Vector3) -> Vector3:
	if not is_inside_tree():
		return pos
	var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * SETTLE_DEEP))
	return pos if hit.is_empty() else hit["position"]

func loose_on_ray(origin: Vector3, dir: Vector3, reach: float, ids: Array) -> String:
	var pool := []
	var c := Vector2i(floori(origin.x / CELL), floori(origin.z / CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			pool.append_array(_cell_items(c + Vector2i(dx, dz)))
	pool.append_array(dropped.values())
	var best := ""
	var best_off := INF
	for it in pool:
		if not ids.has(it["id"]):
			continue
		var at: Vector3 = it["pos"]
		if Vector2(at.x - origin.x, at.z - origin.z).length() > reach + 1.0:
			continue
		var to: Vector3 = _on_ground(at) + Vector3.UP * 0.06 - origin
		var along := to.dot(dir)
		if along < 0.2 or along > reach + 0.3:
			continue
		var off := (to - dir * along).length()
		var allow := 0.3 + 0.25 * float(HazoItems.def(it["id"]).get("size", 0.3))
		if off < allow and off < best_off:
			best_off = off
			best = it["key"]
	return best

func toss(id: StringName, n: int, at: Vector3, contents: Array = [], state := {}) -> void:
	if multiplayer.is_server() and Net.building != null:
		var fire := _campfire_at(at)
		if not fire.is_empty():
			n = HazoFires.feed(fire, id, n)
			Net.building.ext_changed(fire["id"])
			if n <= 0:
				return
	drop_at(id, n, at, contents, state)

func drop_at(id: StringName, n: int, at: Vector3, contents: Array = [], state := {}) -> void:
	var key := "d:%d" % _next_drop
	_next_drop += 1
	var ground := biomes.height(at.x, at.z)
	var it := {"key": key, "id": id, "n": n,
			"pos": Vector3(at.x, maxf(ground, biomes.sea_level - 30.0), at.z),
			"yaw": randf() * TAU}
	if not contents.is_empty():
		it["c"] = HazoInventory._pack(contents)
	it.merge(HazoInventory.state_of(state))
	dropped[key] = it
	_show_drop(it)
	Net.broadcast_drop(key, it)

func _campfire_at(at: Vector3) -> Dictionary:
	for p in Net.building.pieces.values():
		if p.get("type", &"") != &"campfire":
			continue
		var d := (p["pos"] as Vector3) - at
		if Vector2(d.x, d.z).length() <= 0.9 and absf(d.y) <= 2.0:
			return p
	return {}

func drop_slot(s: Dictionary, at: Vector3) -> void:
	if not s.is_empty():
		drop_at(s["id"], int(s["n"]), at, s.get("c", []), HazoInventory.state_of(s))

func drop_everything(p: HazoPlayer) -> void:
	var at := p.global_position
	var k := 0
	for c in [HazoInventory.Place.HOTBAR, HazoInventory.Place.BAG, HazoInventory.Place.GEAR]:
		for i in p.inventory.slots(c).size():
			var s := p.inventory.take(c, i)
			if s.is_empty():
				continue
			var a := float(k) * 2.399963
			drop_slot(s, at + Vector3(cos(a), 0.0, sin(a)) * (0.4 + 0.25 * sqrt(float(k))))
			k += 1
	p.inventory.fit_to_gear()
	_push_inventory(p)

func _push_inventory(p: HazoPlayer) -> void:
	if p.owner_peer != multiplayer.get_unique_id():
		Net.send_inventory(p.owner_peer, p.inventory.to_wire())
	else:
		p.inventory.changed.emit()

func state() -> Dictionary:
	return {"taken": taken.keys(), "dropped": dropped.values()}

func on_state(s: Dictionary) -> void:
	for k in s.get("taken", []):
		_remove(str(k))
	for it in s.get("dropped", []):
		on_dropped(it)

func on_gone(key: String) -> void:
	_remove(key)

func on_dropped(it: Dictionary) -> void:
	dropped[it["key"]] = it
	_show_drop(it)

func _remove(key: String) -> void:
	if key.begins_with("d:"):
		dropped.erase(key)
		if _drop_nodes.has(key):
			_drop_nodes[key].queue_free()
			_drop_nodes.erase(key)
	else:
		taken[key] = true
		var p := key.split(":")
		var cell := Vector2i(int(p[1]), int(p[2]))
		if _cells.has(cell) and _cells[cell].has(key):
			_cells[cell][key].queue_free()
			_cells[cell].erase(key)
	if target == key:
		target = ""
		target_changed.emit("")

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or biomes == null or Net.dedicated:
		return
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.3
		_refresh_cells(cam.global_position)
	_aim(cam)

func _refresh_cells(at: Vector3) -> void:
	var c := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	var built := 0
	for dz in range(-DRAW_CELLS, DRAW_CELLS + 1):
		for dx in range(-DRAW_CELLS, DRAW_CELLS + 1):
			var cell := c + Vector2i(dx, dz)
			if _cells.has(cell):
				continue
			_cells[cell] = {}
			for it in _cell_items(cell):
				_cells[cell][it["key"]] = _make_node(it)
			built += 1
			if built >= 6:
				return
	for cell in _cells.keys():
		if absi(cell.x - c.x) > DRAW_CELLS + 1 or absi(cell.y - c.y) > DRAW_CELLS + 1:
			for n in _cells[cell].values():
				n.queue_free()
			_cells.erase(cell)
	var now := Time.get_ticks_msec()
	for cell in _cells:
		for n in _cells[cell].values():
			if not n.get_meta("settled", false) or int(n.get_meta("resettle", 0)) > now:
				_settle(n)
	for n in _drop_nodes.values():
		if is_instance_valid(n) and (not n.get_meta("settled", false) \
				or int(n.get_meta("resettle", 0)) > now):
			_settle(n)

func resettle_near(at: Vector3, radius: float) -> void:
	var until := Time.get_ticks_msec() + 2000
	var r2 := radius * radius
	var nodes: Array = _drop_nodes.values()
	for cell in _cells:
		nodes.append_array(_cells[cell].values())
	for n: Node3D in nodes:
		if not is_instance_valid(n):
			continue
		var p := n.global_position
		if Vector2(p.x - at.x, p.z - at.z).length_squared() <= r2:
			n.set_meta("resettle", until)

func _show_drop(it: Dictionary) -> void:
	if Net.dedicated or not is_inside_tree():
		return
	if _drop_nodes.has(it["key"]):
		_drop_nodes[it["key"]].queue_free()
	_drop_nodes[it["key"]] = _make_node(it)

func _make_node(it: Dictionary) -> MeshInstance3D:
	var look := HazoItems.look(it["id"])
	var n := MeshInstance3D.new()
	n.set_meta("key", it["key"])
	n.set_meta("id", it["id"])
	if look.is_empty():
		n.mesh = BoxMesh.new()
		(n.mesh as BoxMesh).size = Vector3.ONE * 0.15
		n.set_meta("lift", 0.075)
	else:
		n.mesh = look["mesh"]
		n.scale = Vector3.ONE * float(look["scale"])
		n.set_meta("lift", -(look["aabb"] as AABB).position.y * float(look["scale"]))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_overlay = _idle_glow
	n.rotation.y = float(it["yaw"])
	add_child(n)
	n.global_position = (it["pos"] as Vector3) + Vector3.UP * float(n.get_meta("lift"))
	_settle(n)
	return n

const SETTLE_DEEP := 60.0
func _settle(n: MeshInstance3D) -> void:
	var at := n.global_position
	var space := get_world_3d().direct_space_state
	var top := at + Vector3.UP * 2.0
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, at + Vector3.DOWN * 3.0))
	if hit.is_empty():
		if not _loaded(at):
			return
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(top, at + Vector3.DOWN * SETTLE_DEEP))
		if hit.is_empty():
			return
	n.global_position.y = (hit["position"] as Vector3).y + float(n.get_meta("lift")) - 0.02
	n.set_meta("settled", true)

func _loaded(at: Vector3) -> bool:
	if terrain == null or not terrain.has_method("get_voxel_tool"):
		return true
	var tool_: Object = terrain.call("get_voxel_tool")
	return tool_ == null or bool(tool_.call("is_area_editable",
			AABB(at - Vector3(2.0, 4.0, 2.0), Vector3(4.0, 6.0, 4.0))))

func _aim(cam: Camera3D) -> void:
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best := ""
	var best_off := INF
	var pool := []
	var c := Vector2i(floori(from.x / CELL), floori(from.z / CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cell := c + Vector2i(dx, dz)
			if _cells.has(cell):
				pool.append_array(_cells[cell].values())
	pool.append_array(_drop_nodes.values())
	for n in pool:
		var size := float(HazoItems.def(n.get_meta("id")).get("size", 0.3))
		var to: Vector3 = (n as Node3D).global_position + Vector3.UP * size * 0.35 - from
		var along := to.dot(fwd)
		if along < 0.2 or along > PICK_REACH:
			continue
		var off := (to - fwd * along).length()
		var allow := maxf(0.30 + 0.25 * size, along * 0.12)
		if off < allow and off < best_off:
			best_off = off
			best = n.get_meta("key")
	var local := _local_player()
	if local == null or local.is_dead():
		best = ""
	if best != target:
		_set_highlight(target, false)
		target = best
		_set_highlight(target, true)
		target_changed.emit(target)

func _set_highlight(key: String, on: bool) -> void:
	var n := _node_for(key)
	if n != null:
		n.material_overlay = _highlight if on else _idle_glow

func _node_for(key: String) -> MeshInstance3D:
	if key.is_empty():
		return null
	if _drop_nodes.has(key):
		return _drop_nodes[key]
	for cell in _cells:
		if _cells[cell].has(key):
			return _cells[cell][key]
	return null

func target_info() -> Dictionary:
	var n := _node_for(target)
	if n == null:
		return {}
	var it := lookup(target)
	return {"id": n.get_meta("id"), "n": int(it.get("n", 1))}

func _local_player() -> HazoPlayer:
	return Session.get_player(multiplayer.get_unique_id()) as HazoPlayer

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and not target.is_empty() and not Chat.typing:
		Net.pickup(target)
		get_viewport().set_input_as_handled()
