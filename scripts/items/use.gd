class_name HazoUse
extends Node3D

const REFILL := 900.0
const FORGET := 1800.0
const BUSH_REACH := 2.6
const BUSH_SERVER_REACH := 4.5
const CLAIM_SLACK := 1.2
const COOLDOWN_SLACK := 0.8

const WOOD_POOL := 45
const LOG_POOL := 25
const BUSH_POOL := 6
const BERRY_POOL := 6
const BERRY_BUSH_POOL := 10

var biomes: HazoBiomes
var instancer: Node3D
var library: Resource

var _kinds := {}
var _pools := {}
var _ready_at := {}
var bush_target := {}

signal bush_target_changed

func _ready() -> void:
	if instancer != null:
		library = instancer.get("library")
	_classify_library()
	if not Net.dedicated:
		_ore_materials()
	Net.register_use(self)

func _exit_tree() -> void:
	Net.register_use(null)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _classify_library() -> void:
	if library == null:
		return
	for id in library.call("get_all_item_ids"):
		var it: Resource = library.call("get_item", id)
		if it == null:
			continue
		_kinds[int(id)] = classify_name(str(it.get("name")))
		var shapes = it.get("collision_shapes")
		_kinds[int(id)]["shapes"] = (shapes as Array).size() / 2 if shapes is Array else 0

static func is_leaves(k: Dictionary, shape: int) -> bool:
	var n := int(k.get("shapes", 2))
	return k.get("trunk", false) and n >= 2 and shape == n - 1

static func classify_name(n: String) -> Dictionary:
	var trunk := n.contains("Oak") or n.contains("Tree") or n.contains("Palm") \
			or n.contains("Birch") or n.contains("Willow")
	if trunk:
		return {"kind": "wood", "name": n, "trunk": true}
	if n.contains("Log") or n.contains("Stump") or n.contains("Trunk"):
		return {"kind": "wood", "name": n, "trunk": false}
	if n.contains("Bush"):
		return {"kind": "bush", "name": n, "berries": n.contains("Berries")}
	if n.begins_with("Rock") or n.contains("Boulder") or n.contains("Cliff") \
			or n.contains("OasisRock") or n.contains("Skull"):
		return {"kind": "stone", "name": n}
	return {"kind": "", "name": n}

func kind_of(body: Object) -> Dictionary:
	if body == null or not body.has_method(&"get_library_item_id"):
		return {}
	return _kinds.get(int(body.call(&"get_library_item_id")), {})

func _ore_materials() -> void:
	if library == null:
		return
	var ore_shader := load("res://shaders/toon_prop_ore.gdshader") as Shader
	for id in _kinds:
		if _kinds[id]["kind"] != "stone":
			continue
		var it: Resource = library.call("get_item", id)
		for prop in ["mesh", "_mesh_lod1", "_mesh_lod2", "_mesh_lod3"]:
			var mesh := it.get(prop) as Mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s) as ShaderMaterial
				if m == null or m.shader == ore_shader:
					continue
				var o := m.duplicate() as ShaderMaterial
				o.shader = ore_shader
				mesh.surface_set_material(s, o)

static func pool_key(item_id: int, origin: Vector3) -> String:
	return "v:%d:%d:%d:%d" % [item_id, roundi(origin.x * 10.0), roundi(origin.y * 10.0),
			roundi(origin.z * 10.0)]

static func pool_size(k: Dictionary, size: Vector3) -> int:
	match str(k.get("kind", "")):
		"wood":
			return WOOD_POOL if k.get("trunk", false) else LOG_POOL
		"bush":
			return BUSH_POOL
		"stone":
			return clampi(roundi(size.x * size.y * size.z * 22.0), 8, 240)
	return 0

func draw_pool(key: String, full: int, want: int, refill := REFILL) -> int:
	var now := _now()
	var p: Dictionary = _pools.get(key, {})
	if p.is_empty() or (int(p["left"]) <= 0 and now - float(p["dry_at"]) > refill):
		p = {"left": full, "t": now, "dry_at": -1.0, "refill": refill}
	var got := mini(want, int(p["left"]))
	p["left"] = int(p["left"]) - got
	p["t"] = now
	if int(p["left"]) <= 0 and float(p["dry_at"]) < 0.0:
		p["dry_at"] = now
	_pools[key] = p
	return got

func _forget_old() -> void:
	var now := _now()
	for k in _pools.keys():
		if now - float(_pools[k]["t"]) > maxf(FORGET, float(_pools[k].get("refill", 0.0))):
			_pools.erase(k)

func server_use(peer: int, primary: bool, origin: Vector3, dir: Vector3, claim: Dictionary,
		extra := {}) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead():
		return
	var id := p.held_id()
	var act := crawl_act(id, HazoItems.action(id, primary), p.is_crawling())
	if bool(extra.get("reload", false)) and HazoGuns.is_gun(id):
		act = HazoGuns.RELOAD_ACT
	act = HazoCast.scaled(act, str(_held_slot(p, id).get("m", "")), Net.alloys.seed)
	if act.is_empty():
		return
	var now := _now()
	if now < float(_ready_at.get(peer, 0.0)):
		return
	if p.guarding:
		return
	var cost := HazoVitals.action_cost(act, p.survival)
	if cost > 0.0 and p.vitals != null:
		if not HazoVitals.can_exert(p):
			return
		p.vitals.spend(cost)
	_ready_at[peer] = now + float(act.get("cd", 0.5)) * COOLDOWN_SLACK
	var eye := p.eye_position()
	if origin.distance_to(eye) > 1.5:
		origin = eye
	dir = dir.normalized() if dir.length_squared() > 0.01 else p.aim_direction()
	if HazoItems.def(id).has("cells") and str(act["act"]) != "recharge":
		if not _spend_charge(p, id):
			Net.hit_fx(origin + dir * 0.6, -dir, "spark_dull")
			return
	match str(act["act"]):
		"eat", "drink":
			_consume(p, id, act)
		"fill":
			_fill(p, id, origin, dir)
		"spark":
			_spark(act, origin, dir)
		"read":
			_read(p)
		"recharge":
			_recharge(p, id)
		"throw":
			_throw(p, id, act, origin, dir)
		"draw":
			_shoot(p, id, act, origin, dir, clampf(float(extra.get("draw", 1.0)), 0.0, 1.0))
		"fire":
			_fire(p, id, act, origin, dir, bool(extra.get("aim", false)))
		"reload":
			_reload(p, id)
		"load_mag":
			_load_mag(p, id)
		"hit", "jab":
			_strike(p, act, origin, dir, [0.0], claim)
		"swing", "swipe":
			var turn := signf(float(extra.get("turn", 0.0)))
			var fan := [0.0, -14.0, 14.0] if turn == 0.0 else \
					[-16.0 * turn, -4.0 * turn, 8.0 * turn, 20.0 * turn]
			_strike(p, act, origin, dir, fan, claim)
		"overhead":
			var landed := _strike(p, act, origin, dir, [0.0, 12.0, -12.0], claim, true)
			if not landed and float(act.get("stuck", 0.0)) > 0.0:
				Net.stuck(peer, float(act["stuck"]))
	if _pools.size() > 4000:
		_forget_old()

func _read(p: HazoPlayer) -> void:
	var held := p.held_slot
	if held < 0 or held >= p.inventory.hotbar.size():
		return
	var s: Dictionary = p.inventory.hotbar[held]
	if s.is_empty() or s["id"] != &"recipe_note" or not s.has("m"):
		return
	Net.alloys_learn(p.owner_peer, str(s["m"]))

static func crawl_act(id: StringName, act: Dictionary, crawling: bool) -> Dictionary:
	if not crawling or act.is_empty() or HazoCombat.class_of(id).is_empty():
		return act
	if not str(act.get("act", "")) in HazoCombat.MELEE:
		return {}
	var out := act.duplicate()
	out["act"] = "jab"
	out.erase("stuck")
	return out

func server_use_slot(peer: int, c: int, i: int) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead() \
			or c not in [HazoInventory.Place.HOTBAR, HazoInventory.Place.BAG]:
		return
	var a := p.inventory.slots(c)
	if i < 0 or i >= a.size() or a[i].is_empty():
		return
	var id: StringName = a[i]["id"]
	var act := HazoItems.action(id, true)
	if str(act.get("act", "")) not in ["eat", "drink"]:
		return
	var now := _now()
	if now < float(_ready_at.get(peer, 0.0)):
		return
	_ready_at[peer] = now + float(act.get("cd", 0.5)) * COOLDOWN_SLACK
	_consume(p, id, act, c, i)

func _consume(p: HazoPlayer, id: StringName, act: Dictionary, c := -1, i := -1) -> void:
	var ret := StringName(str(act.get("returns", "")))
	if int(HazoItems.pitcher_fill(id)[0]) > 0:
		if c >= 0:
			var slot: Dictionary = p.inventory.slots(c)[i]
			if slot.is_empty() or slot["id"] != id:
				return
			slot["id"] = ret
			p.inventory.changed.emit()
		elif not _set_held(p, id, ret):
			return
	else:
		var took := int(p.inventory.take(c, i, 1).get("n", 0)) if c >= 0 \
				else HazoCrafting.remove(p.inventory, id, 1)
		if took <= 0:
			return
		if ret != &"":
			var left := p.inventory.add(ret, 1)
			if left > 0:
				Net.items.drop_at(ret, left, p.global_position + p.global_transform.basis.z * -0.6)
	p.net_food = minf(100.0, p.net_food + float(act.get("food", 0.0)))
	p.net_water = minf(100.0, p.net_water + float(act.get("water", 0.0)))
	if float(act.get("hp", 0.0)) > 0.0 and not p.is_dead():
		p.net_health = minf(p.survival.max_health, p.net_health + float(act["hp"]))
	if act.get("sea", false) and p.vitals != null:
		p.vitals.add_status(HazoVitals.Status.SEASICK, p.survival.seasick_seconds)
		p.vitals.add_status(HazoVitals.Status.DEHYDRATED, p.survival.dehydrated_seconds)
	Net.items._push_inventory(p)

func _set_held(p: HazoPlayer, id: StringName, to: StringName) -> bool:
	var i := p.held_slot
	if i < 0 or i >= p.inventory.hotbar.size():
		return false
	var slot: Dictionary = p.inventory.hotbar[i]
	if slot.is_empty() or slot["id"] != id:
		return false
	slot["id"] = to
	p.inventory.changed.emit()
	return true

const FILL_REACH := 3.2

func _fill(p: HazoPlayer, id: StringName, origin: Vector3, dir: Vector3) -> void:
	var f := HazoItems.pitcher_fill(id)
	if int(f[0]) < 0:
		return
	var at := water_in_reach(p, origin, dir)
	if at == Vector3.INF:
		return
	var sea := not biomes.fresh_water(at.x, at.z) if biomes != null else true
	var n := int(f[0])
	if n >= HazoItems.PITCHER_UNITS and bool(f[1]) == sea:
		return
	if _set_held(p, id, HazoItems.pitcher_id(mini(n + 1, HazoItems.PITCHER_UNITS), sea or bool(f[1]) and n > 0)):
		Net.items._push_inventory(p)
		Net.hit_fx(at, Vector3.UP, "water")

func water_in_reach(p: HazoPlayer, origin: Vector3, dir: Vector3) -> Vector3:
	if biomes == null:
		return Vector3.INF
	var sea := biomes.sea_level
	if p.global_position.y < sea - 0.25 and biomes.height(p.global_position.x, p.global_position.z) < sea:
		return Vector3(p.global_position.x, sea, p.global_position.z)
	if dir.y > -0.05:
		return Vector3.INF
	var t := (sea - origin.y) / dir.y
	if t < 0.0 or t > FILL_REACH:
		return Vector3.INF
	var at := origin + dir * t
	if biomes.height(at.x, at.z) >= sea - 0.05:
		return Vector3.INF
	var q := PhysicsRayQueryParameters3D.create(origin, at)
	q.exclude = [p.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return Vector3.INF
	return at

func _spark(act: Dictionary, origin: Vector3, dir: Vector3) -> void:
	var at := origin + dir * 0.55 + Vector3.DOWN * 0.15
	var caught := randf() < float(act.get("chance", 0.3))
	Net.hit_fx(at, -dir, "spark" if caught else "spark_dull")
	if caught and HazoBuilding.current != null:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 2.8)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			HazoBuilding.current.server_spark(hit["collider"])

static func _held_slot(p: HazoPlayer, id: StringName) -> Dictionary:
	var a := p.inventory.hotbar
	if p.held_slot < 0 or p.held_slot >= a.size() or a[p.held_slot].is_empty() \
			or a[p.held_slot]["id"] != id:
		return {}
	return a[p.held_slot]

static func charge_of(s: Dictionary) -> int:
	var full := int(HazoItems.def(s.get("id", &"")).get("cells", 0)) * HazoScrap.CELL
	return int(s.get("e", full))

func _spend_charge(p: HazoPlayer, id: StringName) -> bool:
	var s := _held_slot(p, id)
	if s.is_empty():
		return false
	var e := charge_of(s)
	if e <= 0:
		return false
	s["e"] = e - 1
	if (e - 1) % 4 == 0:
		Net.items._push_inventory(p)
	return true

func _recharge(p: HazoPlayer, id: StringName) -> void:
	var s := _held_slot(p, id)
	if s.is_empty():
		return
	var full := int(HazoItems.def(id).get("cells", 0)) * HazoScrap.CELL
	var e := charge_of(s)
	if e + HazoScrap.CELL > full:
		return
	if HazoCrafting.remove(p.inventory, &"refit_battery", 1) <= 0:
		return
	s["e"] = e + HazoScrap.CELL
	Net.items._push_inventory(p)

func _strike(p: HazoPlayer, act: Dictionary, origin: Vector3, dir: Vector3,
		fan: Array, claim: Dictionary, vertical := false) -> bool:
	var reach := float(act.get("reach", 2.3))
	var space := get_world_3d().direct_space_state
	var right := dir.cross(Vector3.UP)
	var axis := right.normalized() if vertical and right.length() > 0.01 else Vector3.UP
	if fan.size() > 1:
		for deg in fan:
			var d0: Vector3 = dir.rotated(axis, deg_to_rad(float(deg)))
			var q0 := PhysicsRayQueryParameters3D.create(origin, origin + d0 * reach)
			q0.exclude = [p.get_rid()]
			var h0 := space.intersect_ray(q0)
			if not h0.is_empty() and (h0["collider"] is HazoPlayer or target_of(h0["collider"]) != null):
				_resolve(p, act, h0, d0)
				_confirm(p, act, h0["collider"], h0["position"])
				return true
	for deg in fan:
		var d: Vector3 = dir.rotated(axis, deg_to_rad(float(deg)))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + d * reach)
		q.exclude = [p.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and _resolve(p, act, hit, d):
			_confirm(p, act, hit["collider"], hit["position"])
			return hit["collider"] is HazoPlayer or target_of(hit["collider"]) != null
		if _strike_loose(p, act, origin, d, reach if hit.is_empty() else
				origin.distance_to(hit["position"]) + 0.3):
			_confirm(p, act, null, origin + d)
			return false
	if not claim.is_empty():
		_resolve_claim(p, act, origin, dir, reach, claim)
	return false

func _mine(p: HazoPlayer, act: Dictionary, key: String, point: Vector3, normal: Vector3) -> void:
	var veins := HazoMetalVeins.current
	var v: Dictionary = veins.vein(key) if veins != null else {}
	if v.is_empty():
		return
	if int(act.get("gather", {}).get("stone", 0)) <= 0:
		Net.hit_fx(point, normal, "stone_dull")
		return
	var got := draw_pool(key, int(v["full"]), 1, HazoMetalVeins.REFILL)
	if got <= 0:
		Net.hit_fx(point, normal, "dry")
		return
	give_item(p, HazoMetalVeins.nugget_of(v["metal"]), got)
	Net.hit_fx(point, normal, "stone")
	if int(_pools[key]["left"]) <= 0:
		Net.vein_dry(key, HazoMetalVeins.REFILL)

func dry_veins() -> Dictionary:
	var out := {}
	var now := _now()
	for k in _pools:
		if str(k).begins_with("vein:") and int(_pools[k]["left"]) <= 0:
			var left := float(_pools[k].get("refill", REFILL)) - (now - float(_pools[k]["dry_at"]))
			if left > 0.0:
				out[k] = left
	return out

func _resolve(p: HazoPlayer, act: Dictionary, hit: Dictionary, dir: Vector3) -> bool:
	var body: Object = hit["collider"]
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	if body is HazoPlayer:
		var victim := body as HazoPlayer
		var r := HazoCombat.strike_player(victim, blow(p, p.held_id(), act), p.global_position,
				point, "killed by " + Net.display_name(p.owner_peer), p.owner_peer)
		_wear_next = HazoWear.on_player(r, p.held_id(), victim.held_id(), victim.inventory.armor())
		return true
	var target := target_of(body)
	if target != null:
		_hit_target(p, target, act, point, normal, dir)
		return true
	if body is Node and (body as Node).has_meta(&"structure"):
		var b := HazoBuilding.current
		var sid := int((body as Node).get_meta(&"structure"))
		if b != null and b.pieces.has(sid) and HazoBench.is_anvil(b.pieces[sid]["type"]) \
				and p.held_id() == &"smithing_hammer":
			if HazoAnvil.strike(b.pieces[sid], p.held_id()):
				b.ext_changed(sid)
				Net.hit_fx(point, normal, "spark")
				Net.hit_fx(point, normal, "steel")
			else:
				Net.hit_fx(point, normal, "steel_dull")
			return true
		if b != null:
			b.server_damage(sid, float(act.get("build", 0.0)))
		Net.hit_fx(point, normal, "wood_dull")
		return true
	if body is Node and (body as Node).has_meta(&"worked") and Net.worked != null:
		var wkey: String = (body as Node).get_meta(&"worked")
		var we: Dictionary = Net.worked.entries.get(wkey, {})
		if we.is_empty():
			return false
		var wk: Dictionary = _kinds.get(int(we["item"]), {})
		if is_leaves(wk, int(hit.get("shape", 0))) and float(we["felled_at"]) < 0.0:
			return false
		_gather(p, act, wk, wkey, int(we["item"]), we["xf"], Vector3.ONE, point, normal, dir)
		return true
	if body is Node and (body as Node).has_meta(&"vein"):
		_mine(p, act, str((body as Node).get_meta(&"vein")), point, normal)
		return true
	if _is_terrain(body):
		return _dig(p, act, point, normal)
	var k := kind_of(body)
	if k.is_empty() or str(k["kind"]).is_empty():
		return false
	if k["kind"] == "wood" and is_leaves(k, int(hit.get("shape", 0))):
		return false
	var b3 := body as Node3D
	var size := _body_size(b3)
	var item := int(body.call(&"get_library_item_id"))
	_gather(p, act, k, pool_key(item, b3.global_position), item, b3.global_transform,
			size, point, normal, dir)
	return true

func _resolve_claim(p: HazoPlayer, act: Dictionary, origin: Vector3, dir: Vector3,
		reach: float, claim: Dictionary) -> void:
	var point: Vector3 = claim.get("point", Vector3.INF)
	var to := point - origin
	if to.length() > reach + CLAIM_SLACK or to.normalized().dot(dir) < 0.85:
		return
	var k: Dictionary = _kinds.get(int(claim.get("item", -1)), {})
	if k.is_empty() or str(k["kind"]).is_empty():
		return
	if k["kind"] == "wood" and is_leaves(k, int(claim.get("shape", 0))) \
			and not claim.get("felled", false):
		return
	var xf: Transform3D = claim.get("xf", Transform3D(Basis(), claim.get("origin", point)))
	if xf.origin.distance_to(point) > 8.0:
		return
	var key: String = claim.get("worked", pool_key(int(claim["item"]), xf.origin))
	if claim.has("worked"):
		var we: Dictionary = Net.worked.entries.get(key, {}) if Net.worked != null else {}
		if we.is_empty() or int(we["item"]) != int(claim["item"]):
			return
		xf = we["xf"]
	_gather(p, act, k, key, int(claim["item"]), xf, claim.get("size", Vector3.ONE), point,
			claim.get("normal", -dir), dir)
	_confirm(p, act, null, point)

var _wear_next := HazoWear.HIT

func _confirm(p: HazoPlayer, act: Dictionary, body: Object, point: Vector3) -> void:
	_wear(p, _wear_next, point)
	_wear_next = HazoWear.HIT
	var d := HazoItems.def(p.held_id())
	var cls := str(d.get("class", ""))
	var weight := 0.3
	match cls:
		"heavy": weight = 1.0
		"technical": weight = 0.55
		"ranged": weight = 0.6
	var sound := ""
	if body is HazoPlayer or target_of(body) != null:
		weight = maxf(weight, 0.5)
		var t := target_of(body)
		if t == null or not t.has_method(&"hazo_hit_sound"):
			sound = HazoSfx.weapon(cls, str(act.get("act", "")))
	Net.hit_confirm(p.owner_peer, weight, sound, point)

func _wear(p: HazoPlayer, amount: float, point: Vector3) -> void:
	var id := p.held_id()
	if amount <= 0.0 or not HazoWear.wears(id) or _held_slot(p, id).is_empty():
		return
	HazoWear.wear_out(p, p.inventory.hotbar, p.held_slot, amount, point)
	Net.items._push_inventory(p)

func _is_terrain(body: Object) -> bool:
	var w := HazoWorld.current
	return w != null and body != null and body == w.terrain

const DIG_SPOT := 0.8
const DIG_FORGET := 40.0
var _digs := {}
var _dig_rng := RandomNumberGenerator.new()

func _dig(p: HazoPlayer, act: Dictionary, point: Vector3, normal: Vector3) -> bool:
	var tool := str(act.get("dig", ""))
	if tool.is_empty() or biomes == null:
		return false
	var inside := point - normal * 0.3
	var mat := HazoSoil.material_at(biomes, inside)
	var need := int(HazoSoil.HITS.get(tool, {}).get(mat, 0))
	if need <= 0 or HazoWorld.protected(point):
		Net.hit_fx(point, normal, HazoSoil.fx(mat) + "_dull")
		return true
	var now := _now()
	var key := str(Vector3i((inside / DIG_SPOT).floor()))
	var d: Dictionary = _digs.get(key, {})
	if d.is_empty() or now - float(d["t"]) > DIG_FORGET:
		d = {"hits": 0, "t": now}
	d["hits"] = int(d["hits"]) + 1
	d["t"] = now
	if int(d["hits"]) < need:
		_digs[key] = d
		Net.hit_fx(point, normal, HazoSoil.fx(mat))
		Net.crack_fx(key, point, normal, float(d["hits"]) / float(need), true)
		return true
	_digs.erase(key)
	Net.crack_fx(key, point, normal, 1.0, true)
	Net.server_edit(point - normal * 0.25, HazoSoil.BITE, false)
	for drop in HazoSoil.drops(mat, _dig_rng):
		give_item(p, drop[0], int(drop[1]))
	if mat == HazoSoil.STONE:
		var nug := HazoMetalVeins.dug_nugget(biomes, inside, _dig_rng)
		if nug != &"":
			give_item(p, nug, 1)
	Net.hit_fx(point, normal, HazoSoil.fx(mat))
	if _digs.size() > 2000:
		for k in _digs.keys():
			if now - float(_digs[k]["t"]) > DIG_FORGET:
				_digs.erase(k)
	return true

static func _body_size(b: Node3D) -> Vector3:
	var co := b as CollisionObject3D
	if co == null:
		return Vector3.ONE
	var owners := co.get_shape_owners()
	if owners.is_empty():
		return Vector3.ONE
	var sh := co.shape_owner_get_shape(owners[0], 0)
	var ab := AABB()
	if sh is ConvexPolygonShape3D:
		var pts := (sh as ConvexPolygonShape3D).points
		if pts.is_empty():
			return Vector3.ONE
		ab = AABB(pts[0], Vector3.ZERO)
		for v in pts:
			ab = ab.expand(v)
	elif sh is BoxShape3D:
		ab = AABB(Vector3.ZERO, (sh as BoxShape3D).size)
	else:
		return Vector3.ONE
	return ab.size * b.global_transform.basis.get_scale()

func _gather(p: HazoPlayer, act: Dictionary, k: Dictionary, key: String, item: int,
		xf: Transform3D, size: Vector3, point: Vector3, normal: Vector3, dir: Vector3) -> void:
	var kind := str(k["kind"])
	var gather: Dictionary = act.get("gather", {})
	var want := int(gather.get(kind, 0))
	var ore := HazoOre.at_hit(point, dir) if kind == "stone" else HazoOre.NONE
	var fx := kind
	if ore == HazoOre.QUARTZ:
		fx = "quartz"
	elif ore == HazoOre.PYRITE:
		fx = "pyrite"
	if want <= 0:
		Net.hit_fx(point, normal, fx + "_dull")
		return
	var got := 0
	if kind in ["wood", "stone"] and Net.worked != null:
		got = Net.worked.server_work(key, item, xf, k, size, want, point, p.global_position)
	else:
		got = draw_pool(key, pool_size(k, size), want)
	if got <= 0:
		Net.hit_fx(point, normal, "dry")
		return
	if kind == "stone" and Net.worked != null and Net.worked.entries.has(key):
		var e: Dictionary = Net.worked.entries[key]
		Net.crack_fx(key, point, normal,
				1.0 - float(e["left"]) / maxf(1.0, float(e["full"])), false)
	var give: StringName = &"wood"
	if kind == "stone":
		give = &"stone"
	elif kind == "bush":
		give = &"bramble"
	give_item(p, give, got)
	if ore == HazoOre.QUARTZ:
		give_item(p, &"quartz_shard", 1)
	elif ore == HazoOre.PYRITE:
		give_item(p, &"pyrite_nugget", 1)
	Net.hit_fx(point, normal, fx)

func _strike_loose(p: HazoPlayer, act: Dictionary, origin: Vector3, dir: Vector3, reach: float) -> bool:
	if int(act.get("gather", {}).get("stone", 0)) <= 0 or Net.items == null:
		return false
	var key := Net.items.loose_on_ray(origin, dir, reach, [&"pebble", &"rock"])
	if key.is_empty():
		return false
	var it := Net.items.lookup(key)
	if it.is_empty() or not HazoGroundItems.in_reach(p.global_position, it["pos"]):
		return false
	var n := 1 if it["id"] == &"pebble" else 3
	Net.items.server_remove(key)
	give_item(p, &"stone", n * int(it.get("n", 1)))
	Net.hit_fx((it["pos"] as Vector3) + Vector3.UP * 0.05, Vector3.UP, "stone")
	return true

func blow(p: HazoPlayer, id: StringName, act: Dictionary) -> Dictionary:
	var b := HazoCombat.blow_of(id, act)
	var c := p.survival
	var speed := Vector3(p.velocity.x, 0.0, p.velocity.z).length()
	match str(act.get("act", "")):
		"jab":
			b["dmg"] *= 1.0 + c.jab_speed_bonus * maxf(0.0, speed - p.config.walk_speed)
		"overhead", "hit":
			if p.velocity.y < -1.0 and not p.is_on_floor():
				b["dmg"] *= minf(c.fall_blow_cap, 1.0 + c.fall_blow_bonus * -p.velocity.y)
	if b["class"] == "heavy" and speed >= c.charge_speed:
		b["charge"] = true
		b["knock"] = float(b["knock"]) * c.charge_knock
	return b

func _hurt(from: HazoPlayer, to: HazoPlayer, b: Dictionary, point: Vector3, _normal: Vector3,
		melee := true) -> int:
	return HazoCombat.strike_player(to, b, from.global_position, point,
			"killed by " + Net.display_name(from.owner_peer), from.owner_peer, melee)

const PULL_REACH := 2.6

func server_pull(puller: int, peer: int) -> void:
	var by := Session.get_player(puller) as HazoPlayer
	var from := Session.get_player(peer) as HazoPlayer
	if by == null or from == null or by.is_dead() or from.net_embedded.is_empty():
		return
	if by != from and by.global_position.distance_to(from.global_position) > PULL_REACH:
		return
	var slot := from.unembed_slot()
	if slot.is_empty():
		return
	if HazoInventory.state_of(slot).is_empty():
		give_item(by, slot["id"], 1)
	elif by.inventory.put(slot):
		Net.items._push_inventory(by)
		Net.notify_picked(by.owner_peer, str(slot["id"]), 1)
	else:
		Net.items.drop_at(slot["id"], 1, by.global_position + by.global_transform.basis.z * -0.6,
				[], slot)
	if not from.is_dead() and from.vitals != null:
		from.vitals.damage(from.survival.pull_out_damage, "bled out")
		from.vitals.wound("cut")
	Net.hit_fx(from.global_position + Vector3.UP * 1.2, Vector3.UP, "flesh")

func stagger(peer: int, seconds: float) -> void:
	_ready_at[peer] = maxf(float(_ready_at.get(peer, 0.0)), _now() + seconds)

const TARGET_GROUP := &"hazo_target"

static func target_of(body: Object) -> Node:
	var n := body as Node
	while n != null:
		if n.is_in_group(TARGET_GROUP) and n.has_method(&"hazo_hit"):
			return n
		n = n.get_parent()
	return null

func _hit_target(p: HazoPlayer, target: Node, act: Dictionary, point: Vector3,
		normal: Vector3, dir: Vector3) -> void:
	var b := blow(p, p.held_id(), act)
	var dmg := float(b["dmg"])
	var head := target.has_method(&"hazo_is_head") and bool(target.call(&"hazo_is_head", point))
	if head:
		dmg *= p.survival.head_multiplier
	var info := {"dmg": dmg, "point": point, "normal": normal,
			"dir": dir, "act": str(act.get("act", "")), "item": str(p.held_id()),
			"peer": p.owner_peer, "head": head, "wound": b["wound"], "knock": b["knock"],
			"class": b["class"], "charge": b["charge"]}
	target.call(&"hazo_hit", info)
	Net.target_fx(target.get_path(), info)
	var armour := float(target.call(&"hazo_armor")) if target.has_method(&"hazo_armor") else 0.0
	_wear_next = HazoWear.HIT * (1.0 + HazoWear.ARMOURED * armour)

func give_item(p: HazoPlayer, id: StringName, n: int) -> void:
	if n <= 0:
		return
	var left := p.inventory.add(id, n)
	if left < n:
		Net.items._push_inventory(p)
		Net.notify_picked(p.owner_peer, str(id), n - left)
	if left > 0:
		Net.items.drop_at(id, left, p.global_position + p.global_transform.basis.z * -0.6)

var _darts := []
const GRAVITY := 9.8
var _cool_t := 0.0

func _throw(p: HazoPlayer, id: StringName, act: Dictionary, origin: Vector3, dir: Vector3) -> void:
	var state := HazoInventory.state_of(_held_slot(p, id))
	if not _held_slot(p, id).is_empty():
		p.inventory.take(HazoInventory.Place.HOTBAR, p.held_slot, 1)
	elif HazoCrafting.remove(p.inventory, id, 1) <= 0:
		return
	Net.items._push_inventory(p)
	_launch(p, id, act, origin, dir, float(act.get("speed", 24.0)), 1.0, state)

func _shoot(p: HazoPlayer, id: StringName, act: Dictionary, origin: Vector3, dir: Vector3,
		draw: float) -> void:
	var ammo := ammo_for(p.inventory, act.get("ammo", ""))
	if ammo == &"" or HazoCrafting.remove(p.inventory, ammo, 1) <= 0:
		return
	Net.items._push_inventory(p)
	var k := lerpf(float(act.get("draw_min", 0.3)), 1.0, draw)
	var shot := act.duplicate()
	var a := HazoItems.def(ammo)
	shot["dmg"] = float(act.get("dmg", 30.0)) * k * float(a.get("ammo_dmg", 1.0))
	_launch(p, ammo, shot, origin, dir, float(act.get("speed", 50.0)) * lerpf(0.4, 1.0, draw)
			* float(a.get("ammo_speed", 1.0)), 1.0)

func _cool_all(dt: float) -> void:
	if Session.players != null:
		for p in Session.players.get_children():
			var hp := p as HazoPlayer
			if hp == null or hp.inventory == null:
				continue
			var a := HazoGuns.cool(hp.inventory.hotbar, dt)
			var b := HazoGuns.cool(hp.inventory.bag, dt)
			if (a or b) and Net.items != null:
				Net.items._push_inventory(hp)
				hp.inventory.changed.emit()
	if Net.building != null:
		for id in Net.building.pieces:
			var pc: Dictionary = Net.building.pieces[id]
			if not pc.has("slots") or (HazoFires.is_fire(pc.get("type", &"")) and bool(pc.get("lit", false))):
				continue
			if HazoGuns.cool(pc["slots"], dt):
				Net.building.ext_changed(id)
	if Net.items != null:
		for key in Net.items.dropped.keys():
			var it: Dictionary = Net.items.dropped[key]
			if not HazoStamping.is_molten(it.get("id", &"")):
				continue
			var h := float(it.get("h", HazoGuns.MOLTEN_SECONDS)) - dt
			it["h"] = h
			if h <= 0.0:
				var at: Vector3 = it["pos"]
				var into := HazoStamping.cooled(it)
				Net.items.server_remove(key)
				Net.items.drop_at(into["id"], int(into["n"]), at + Vector3.UP * 0.1, [],
						HazoInventory.state_of(into))

func _fire(p: HazoPlayer, id: StringName, act: Dictionary, origin: Vector3, dir: Vector3,
		aimed := false) -> void:
	var s := _held_slot(p, id)
	var g := HazoGuns.gun(id)
	if s.is_empty() or g.is_empty():
		return
	var muzzle := origin + dir * 0.6
	if not HazoGuns.ready_to_fire(s):
		Net.gun_fx(muzzle, dir, "dry", p.owner_peer)
		return
	if randf() < HazoGuns.jam_chance(s):
		s["j"] = 1
		Net.items._push_inventory(p)
		Net.gun_fx(muzzle, dir, "dry", p.owner_peer)
		return
	var per := HazoGuns.per_shot_now(s)
	var kind := HazoGuns.loaded_kind(s, HazoGuns.ammo_of(g))
	var mods := HazoGuns.round_mods(kind, Net.alloys.seed)
	HazoGuns.spend(s, per)
	Net.gun_fx(muzzle, dir, str(id), p.owner_peer)
	var shot := act.duplicate()
	shot["round"] = HazoGuns.kind_id(kind) if kind != "" else HazoGuns.ammo_of(g)[0]
	if mods.is_empty():
		shot["armor_mult"] = HazoGuns.ARMOR_WEAK
	else:
		shot["dmg"] = float(act.get("dmg", 10.0)) * float(mods["dmg"])
		shot["speed"] = float(act.get("speed", 60.0)) * float(mods["speed"])
		shot["armor_mult"] = 1.0 - float(mods["pierce"])
	if aimed:
		shot["spread"] = float(act.get("spread", 1.0)) * float(g.get("aim_spread", 1.0))
	if bool(g.get("burst", false)):
		for k in per:
			if k == 0:
				_pellets(p, g, shot, origin, dir)
			else:
				get_tree().create_timer(float(act.get("burst_gap", 0.07)) * k).timeout.connect(func():
					if is_instance_valid(p) and not p.is_dead():
						_pellets(p, g, shot, p.eye_position(), p.aim_direction()))
	else:
		for _k in per:
			_pellets(p, g, shot, origin, dir)
	var i := p.held_slot
	HazoWear.wear_out(p, p.inventory.hotbar, i, float(act.get("wear", 1.0)), muzzle)
	Net.items._push_inventory(p)

func _pellets(p: HazoPlayer, g: Dictionary, act: Dictionary, origin: Vector3, dir: Vector3) -> void:
	var ammo: StringName = act.get("round", HazoGuns.ammo_of(g)[0])
	var spread := deg_to_rad(float(act.get("spread", 1.0)))
	for _k in int(g.get("pellets", 1)):
		var side := dir.cross(Vector3.UP)
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized()
		var up := side.cross(dir).normalized()
		var r := spread * sqrt(randf())
		var a := randf() * TAU
		var d := (dir + side * tan(r) * cos(a) + up * tan(r) * sin(a)).normalized()
		_launch(p, ammo, act, origin, d, float(act.get("speed", 60.0)), 1.0, {}, true)

func _reload(p: HazoPlayer, id: StringName) -> void:
	var s := _held_slot(p, id)
	if s.is_empty() or not HazoGuns.is_gun(id):
		return
	var t := HazoGuns.reload_time(p.inventory, s)
	if t > 0.0 and HazoGuns.reload_gun(p.inventory, s):
		_ready_at[p.owner_peer] = _now() + t * COOLDOWN_SLACK
		Net.items._push_inventory(p)
		Net.gun_fx(p.eye_position() + p.aim_direction() * 0.5, p.aim_direction(), "reload_" + str(id), p.owner_peer)

func _load_mag(p: HazoPlayer, id: StringName) -> void:
	var s := _held_slot(p, id)
	if s.is_empty() or not HazoGuns.is_mag(id):
		return
	var t := HazoGuns.load_time(p.inventory, s)
	if t > 0.0 and HazoGuns.load_mag(p.inventory, s):
		_ready_at[p.owner_peer] = _now() + t * COOLDOWN_SLACK
		Net.items._push_inventory(p)
		Net.gun_fx(p.eye_position() + p.aim_direction() * 0.5, p.aim_direction(), "reload_sprayer", p.owner_peer)

static func ammo_for(inv: HazoInventory, ammo: Variant) -> StringName:
	if ammo is String or ammo is StringName:
		return StringName(str(ammo))
	for a in [inv.hotbar, inv.bag]:
		for s in a:
			if not s.is_empty() and (ammo as Array).has(s["id"]):
				return s["id"]
	return &""

func _launch(p: HazoPlayer, id: StringName, act: Dictionary, origin: Vector3, dir: Vector3,
		speed: float, _k: float, state := {}, spent := false) -> void:
	var vel := dir * speed
	var from := origin + dir * 0.4
	var b := HazoCombat.blow_of(p.held_id(), act)
	if act.has("armor_mult"):
		b["armor_mult"] = float(act["armor_mult"])
	var d := {"p": p, "pos": from, "start": from, "vel": vel, "id": id, "t": 0.0,
			"dmg": float(act.get("dmg", 30.0)), "blow": b,
			"far": 0.0 if spent else float(act.get("far", 0.0)),
			"state": state, "spent": spent,
			"embeds": not spent and bool(HazoItems.def(id).get("embeds", false))}
	if spent:
		d["falloff"] = [float(act.get("near", 10.0)), float(act.get("far", 40.0)), float(act.get("fmin", 0.4))]
	_darts.append(d)
	Net.dart_fx(from, vel, str(id))

func _physics_process(delta: float) -> void:
	if not _flying.is_empty():
		_fly_drawn(delta)
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		_cool_t += delta
		if _cool_t >= 1.0:
			_cool_all(_cool_t)
			_cool_t = 0.0
	if _darts.is_empty() or not multiplayer.is_server():
		return
	var space := get_world_3d().direct_space_state
	for d in _darts.duplicate():
		var from: Vector3 = d["pos"]
		d["vel"] = (d["vel"] as Vector3) + Vector3.DOWN * GRAVITY * delta
		var to: Vector3 = from + (d["vel"] as Vector3) * delta
		d["t"] = float(d["t"]) + delta
		var q := PhysicsRayQueryParameters3D.create(from, to)
		var thrower := d["p"] as HazoPlayer
		if is_instance_valid(thrower):
			q.exclude = [thrower.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() or float(d["t"]) > 6.0:
			_darts.erase(d)
			var at: Vector3 = to if hit.is_empty() else hit["position"]
			var tgt := target_of(hit["collider"]) if not hit.is_empty() else null
			var fly := (d["vel"] as Vector3).normalized()
			var dmg := float(d["dmg"]) * (1.0 + float(d["far"]) * at.distance_to(d["start"]))
			if d.has("falloff"):
				var fo: Array = d["falloff"]
				dmg *= HazoGuns.falloff(at.distance_to(d["start"]), fo[0], fo[1], fo[2])
			var b: Dictionary = (d["blow"] as Dictionary).duplicate()
			b["dmg"] = dmg
			var kept := false
			if not hit.is_empty() and hit["collider"] is HazoPlayer and is_instance_valid(thrower):
				var victim := hit["collider"] as HazoPlayer
				var r := _hurt(thrower, victim, b, at, hit["normal"], false)
				if d["embeds"] and r in [HazoCombat.Result.HIT, HazoCombat.Result.BREAK] \
						and not victim.is_dead():
					victim.embed(d["id"], at, fly, d.get("state", {}))
					kept = true
			elif tgt != null and is_instance_valid(thrower):
				var head := tgt.has_method(&"hazo_is_head") and bool(tgt.call(&"hazo_is_head", at))
				var info := {"dmg": dmg * (thrower.survival.head_multiplier if head else 1.0),
						"point": at, "normal": hit["normal"], "dir": fly, "act": "throw",
						"item": str(d["id"]), "peer": thrower.owner_peer, "head": head,
						"wound": b["wound"], "knock": b["knock"], "class": b["class"]}
				tgt.call(&"hazo_hit", info)
				Net.target_fx(tgt.get_path(), info)
				if d["embeds"] and tgt.has_method(&"hazo_embed"):
					tgt.call(&"hazo_embed", str(d["id"]), at, fly)
					kept = true
			elif not hit.is_empty() and (hit["collider"] as Node).has_meta(&"structure") \
					and HazoBuilding.current != null:
				HazoBuilding.current.server_damage(int((hit["collider"] as Node).get_meta(&"structure")), 2.0)
			if not kept and not bool(d.get("spent", false)):
				Net.items.toss(d["id"], 1, at, [], d.get("state", {}))
		else:
			d["pos"] = to

func server_pick_bush(peer: int, claim: Dictionary) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead():
		return
	var origin: Vector3 = claim.get("origin", Vector3.INF)
	if p.global_position.distance_to(origin) > BUSH_SERVER_REACH:
		return
	var k: Dictionary = _kinds.get(int(claim.get("item", -1)), {})
	if k.get("kind", "") != "bush":
		return
	var full := BERRY_BUSH_POOL if k.get("berries", false) else BERRY_POOL
	var got := draw_pool("b" + pool_key(int(claim["item"]), origin), full, 2)
	if got > 0:
		give_item(p, &"berries", got)

func local_claim(origin: Vector3, dir: Vector3, reach: float, exclude: Array) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * reach)
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var b := hit["collider"] as Node3D
	if b != null and b.has_meta(&"worked") and Net.worked != null:
		var key: String = b.get_meta(&"worked")
		var e: Dictionary = Net.worked.entries.get(key, {})
		if e.is_empty():
			return {}
		return {"item": int(e["item"]), "origin": (e["xf"] as Transform3D).origin, "xf": e["xf"],
				"worked": key, "felled": float(e["felled_at"]) >= 0.0, "point": hit["position"],
				"normal": hit["normal"], "shape": int(hit.get("shape", 0))}
	if b == null or not b.has_method(&"get_library_item_id"):
		return {}
	return {"item": int(b.call(&"get_library_item_id")), "origin": b.global_position,
			"xf": b.global_transform, "size": _body_size(b), "point": hit["position"],
			"normal": hit["normal"], "shape": int(hit.get("shape", 0))}

func _process(_delta: float) -> void:
	if Net.dedicated:
		return
	_aim_bush()

func _aim_bush() -> void:
	var cam := get_viewport().get_camera_3d()
	var me := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	var found := {}
	if cam != null and me != null and not me.is_dead() \
			and (Net.items == null or Net.items.target.is_empty()):
		var c := local_claim(cam.global_position, -cam.global_transform.basis.z,
				BUSH_REACH + 1.0, [me.get_rid()])
		if not c.is_empty() and _kinds.get(int(c["item"]), {}).get("kind", "") == "bush" \
				and (c["point"] as Vector3).distance_to(me.eye_position()) < BUSH_REACH + 0.6:
			found = c
	var same: bool = found.get("origin", Vector3.INF) == bush_target.get("origin", Vector3.INF)
	if not same:
		bush_target = found
		bush_target_changed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact") or Chat.typing:
		return
	if not bush_target.is_empty():
		Net.pick_bush(bush_target)
		get_viewport().set_input_as_handled()
		return
	var n := interactable_ahead()
	if n != null:
		Net.interact(n.get_path())
		get_viewport().set_input_as_handled()
		return
	var other := player_ahead(PULL_REACH)
	if other != null and not other.net_embedded.is_empty():
		Net.pull_embedded(other.owner_peer)
		get_viewport().set_input_as_handled()
		return
	var me := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	if me != null and not me.net_embedded.is_empty() and _e_is_free():
		Net.pull_embedded(me.owner_peer)
		get_viewport().set_input_as_handled()

func _e_is_free() -> bool:
	if Net.items != null and not Net.items.target.is_empty():
		return false
	var b := HazoBuilding.current
	if b != null and (b.door_target >= 0 or b.station_target >= 0):
		return false
	if Net.bodies != null and int(Net.bodies.get("target")) >= 0:
		return false
	if Net.loot != null and not Net.loot.target.is_empty():
		return false
	return true

func player_ahead(reach: float) -> HazoPlayer:
	var cam := get_viewport().get_camera_3d()
	var me := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	if cam == null or me == null:
		return null
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_transform.basis.z * reach)
	q.exclude = [me.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.get("collider") as HazoPlayer if not hit.is_empty() else null

func interactable_ahead() -> Node:
	var cam := get_viewport().get_camera_3d()
	var me := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	if cam == null or me == null or me.is_dead():
		return null
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_transform.basis.z * 2.8)
	q.exclude = [me.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var n: Node = hit.get("collider") as Node if not hit.is_empty() else null
	while n != null:
		if n.is_in_group(Net.INTERACT_GROUP) and n.has_method(&"hazo_interact"):
			return n
		n = n.get_parent()
	return null

const FX_COLORS := {
	"wood": Color(0.62, 0.45, 0.27), "stone": Color(0.62, 0.62, 0.64),
	"bush": Color(0.32, 0.48, 0.20), "quartz": Color(1.0, 0.88, 0.95),
	"pyrite": Color(0.95, 0.78, 0.30), "flesh": Color(0.55, 0.06, 0.06),
	"dry": Color(0.55, 0.52, 0.48),
	"soil_grass": Color(0.36, 0.48, 0.20), "soil_dirt": Color(0.42, 0.30, 0.19),
	"soil_sand": Color(0.80, 0.73, 0.52), "soil_gravel": Color(0.53, 0.51, 0.47),
	"soil_terracotta": Color(0.72, 0.40, 0.26), "soil_stone": Color(0.58, 0.58, 0.60),
	"soil_ice": Color(0.80, 0.92, 1.0), "water": Color(0.55, 0.75, 0.95),
	"spark": Color(1.0, 0.75, 0.25), "steel": Color(0.86, 0.88, 0.92),
	"molten": Color(1.0, 0.55, 0.18), "stamp": Color(0.70, 0.72, 0.76),
}

func show_fx(point: Vector3, normal: Vector3, kind: String) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(point) > 60.0:
		return
	var dull := kind.ends_with("_dull")
	var base := kind.trim_suffix("_dull")
	var col: Color = FX_COLORS.get(base, Color(0.6, 0.6, 0.6))
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 4 if dull or kind == "dry" else 12
	p.lifetime = 0.55
	p.direction = normal
	p.spread = 55.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 3.2
	p.gravity = Vector3.DOWN * 9.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var m := BoxMesh.new()
	m.size = Vector3.ONE * (0.03 if base != "flesh" else 0.02)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if base in ["quartz", "pyrite", "spark", "steel", "molten", "stamp"] \
			else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.material = mat
	p.mesh = m
	add_child(p)
	p.global_position = point + normal * 0.03
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func show_gun(at: Vector3, dir: Vector3, kind: String) -> void:
	HazoSfx.gun(self, kind, at)
	if not HazoGuns.is_gun(StringName(kind)) \
			or not bool(HazoGuns.gun(StringName(kind))["fire"].get("smoke", false)):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(at) > 80.0:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = 10
	p.lifetime = 1.6
	p.direction = dir
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.gravity = Vector3.UP * 0.4
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = curve
	var m := SphereMesh.new()
	m.radius = 0.06
	m.height = 0.12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.72, 0.7, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)

func show_dart(from: Vector3, vel: Vector3, id := &"crude_dart") -> void:
	var look := HazoItems.look(id)
	var n := MeshInstance3D.new()
	if not look.is_empty():
		n.mesh = look["mesh"]
		n.scale = Vector3.ONE * float(look["scale"])
	add_child(n)
	n.global_position = from
	n.set_meta("vel", vel)
	n.set_meta("t", 0.0)
	_flying.append(n)

var _flying: Array[MeshInstance3D] = []

func _fly_drawn(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	for n in _flying.duplicate():
		var v: Vector3 = n.get_meta("vel")
		v += Vector3.DOWN * GRAVITY * delta
		var to: Vector3 = n.global_position + v * delta
		var q := PhysicsRayQueryParameters3D.create(n.global_position, to)
		var hit := space.intersect_ray(q)
		var t := float(n.get_meta("t")) + delta
		if not hit.is_empty() or t > 6.0:
			_flying.erase(n)
			n.queue_free()
			continue
		n.set_meta("vel", v)
		n.set_meta("t", t)
		n.global_position = to
		if v.length_squared() > 0.01:
			n.basis = Basis(Quaternion(Vector3.UP, v.normalized())).scaled(n.scale)
