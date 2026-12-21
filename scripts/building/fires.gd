class_name HazoFires
extends RefCounted

const FUEL := {
	&"wood": {"burn": 30.0, "heat": 1.0, "then": &"charcoal"},
	&"fiber": {"burn": 8.0, "heat": 0.5},
	&"coke": {"burn": 90.0, "heat": 2.5, "cast": true},
}
const CHARCOAL := {"burn": 40.0, "heat": 1.5, "cast": true}
const _KINDLING := {
	&"twig": {"burn": 6.0, "heat": 0.6},
	&"branch": {"burn": 20.0, "heat": 0.9},
	&"pole": {"burn": 60.0, "heat": 1.0, "then": &"charcoal"},
}

static func fuel_of(id: StringName) -> Dictionary:
	if id == &"charcoal":
		return CHARCOAL
	return FUEL.get(id, _KINDLING.get(id, {}))

static func is_fuel(id: StringName) -> bool:
	return FUEL.has(id) or _KINDLING.has(id) or id == &"charcoal"

const COOK := {&"clay": &"baked_clay", &"water": &"fresh_water", &"wood": &"charcoal"}
const COOK_SECONDS := 12.0

const METAL := {
	&"scrap_sheet": 1.0, &"rusty_parts": 1.0, &"gear": 1.0, &"pipe": 1.0,
	&"scrap_blade": 1.0, &"blade": 1.0, &"assorted_metals": 1.0, &"nails": 0.25,
}

const MELT_SECONDS := 20.0

const TYPES := {
	&"campfire": {"heat": 0.6, "cook": 0.0, "crucible": true,
			"slots": ["fuel", "fuel", "crucible", "metal", "metal", "metal", "out", "out", "out",
				"nugget", "nugget", "nugget", "nugget", "nugget", "nugget"]},
	&"crude_stove": {"heat": 1.5, "cook": 1.0, "crucible": false,
			"slots": ["fuel", "fuel", "fuel", "metal", "metal", "metal", "out", "out", "out",
				"cook", "cook", "cooked", "cooked", "nugget", "nugget", "nugget", "nugget", "nugget", "nugget"]},
	&"scrap_stove": {"heat": 0.0, "cook": 1.2, "crucible": false,
			"slots": ["fuel", "fuel", "fuel", "cook", "cook", "cooked", "cooked"]},
	&"fire_table": {"heat": 3.0, "cook": 0.0, "crucible": false,
			"slots": ["fuel", "fuel", "fuel", "metal", "metal", "metal", "metal", "out", "out", "out", "out",
				"nugget", "nugget", "nugget", "nugget", "nugget", "nugget"]},
	&"furnace": {"heat": 0.0, "cook": 2.5, "crucible": false,
			"slots": ["fuel", "fuel", "fuel", "cook", "cook", "cook", "cooked", "cooked", "cooked"]},
}

const HINTS := {"fuel": "fuel", "crucible": "crucible", "metal": "metal", "out": "ingots",
	"cook": "to cook", "cooked": "cooked", "nugget": "nugget"}

static func is_fire(type: StringName) -> bool:
	return TYPES.has(type)

static func fresh(type: StringName) -> Dictionary:
	var slots := []
	for _r in TYPES[type]["slots"]:
		slots.append({})
	return {"slots": slots, "lit": false, "burn": 0.0, "fuel_heat": 0.0, "melt": 0.0, "pool": 0.0,
			"fuel": &"", "cooking": 0.0, "alloying": 0.0}

static func pad(p: Dictionary) -> void:
	var roles := roles_of(p.get("type", &""))
	if not (p.get("slots") is Array):
		p["slots"] = []
	while (p["slots"] as Array).size() < roles.size():
		(p["slots"] as Array).append({})

static func roles_of(type: StringName) -> Array:
	return TYPES.get(type, {}).get("slots", [])

static func hints(type: StringName) -> Array:
	var out := []
	for r in roles_of(type):
		out.append(HINTS.get(r, ""))
	return out

static func accepts(type: StringName, i: int, id: StringName) -> bool:
	var roles := roles_of(type)
	if i < 0 or i >= roles.size():
		return false
	match str(roles[i]):
		"fuel":
			return is_fuel(id)
		"crucible":
			return id == &"crucible"
		"metal":
			return METAL.has(id)
		"cook":
			return COOK.has(id) or id == &"ingot" or id == &"metal_pellets"
		"nugget":
			return HazoAlloys.is_nugget(id)
	return false

static func cast_fuel(p: Dictionary) -> bool:
	var f := StringName(p.get("fuel", &""))
	return f == &"charcoal" or bool(fuel_of(f).get("cast", false))

static func can_melt(p: Dictionary) -> bool:
	var t: Dictionary = TYPES.get(p["type"], {})
	if float(t.get("heat", 0.0)) <= 0.0:
		return false
	if bool(t.get("crucible", false)):
		var roles: Array = t["slots"]
		var slots: Array = p["slots"]
		for i in roles.size():
			if roles[i] == "crucible" and i < slots.size() and not slots[i].is_empty():
				return true
		return false
	return true

static func has_fuel(p: Dictionary) -> bool:
	return _first(p, "fuel") >= 0

static func light(p: Dictionary) -> bool:
	if bool(p.get("lit", false)):
		return false
	if float(p.get("burn", 0.0)) <= 0.0 and not _take_fuel(p):
		return false
	p["lit"] = true
	return true

static func rate(p: Dictionary) -> float:
	if not bool(p.get("lit", false)) or not can_melt(p) or _first(p, "metal") < 0 or not cast_fuel(p):
		return 0.0
	return float(TYPES[p["type"]]["heat"]) * float(p.get("fuel_heat", 0.0))

static func tick(p: Dictionary, dt: float) -> bool:
	if not bool(p.get("lit", false)):
		return false
	var changed := false
	var r := rate(p)
	if r > 0.0:
		var mi := _first(p, "metal")
		var worth := float(METAL[p["slots"][mi]["id"]])
		p["melt"] = float(p.get("melt", 0.0)) + dt * r / (MELT_SECONDS * worth)
		if float(p["melt"]) >= 1.0:
			p["melt"] = 0.0
			if _melt_one(p, mi, worth):
				changed = true
			else:
				p["melt"] = 1.0
	else:
		p["melt"] = 0.0 if _first(p, "metal") < 0 else float(p.get("melt", 0.0))
	if _alloy(p, dt):
		changed = true
	if _cook(p, dt):
		changed = true
	p["burn"] = float(p.get("burn", 0.0)) - dt
	if float(p["burn"]) <= 0.0:
		changed = true
		var then := StringName(fuel_of(StringName(p.get("fuel", &""))).get("then", &""))
		if then == &"charcoal":
			p["fuel"] = &"charcoal"
			p["burn"] = float(CHARCOAL["burn"])
			p["fuel_heat"] = float(CHARCOAL["heat"])
		elif not _take_fuel(p):
			p["lit"] = false
			p["burn"] = 0.0
			p["fuel_heat"] = 0.0
			p["fuel"] = &""
	return changed

static func _cook(p: Dictionary, dt: float) -> bool:
	var k := float(TYPES.get(p["type"], {}).get("cook", 0.0))
	var ci := _first(p, "cook")
	if k <= 0.0 or ci < 0:
		p["cooking"] = 0.0
		return false
	p["cooking"] = float(p.get("cooking", 0.0)) + dt * k * maxf(float(p.get("fuel_heat", 0.0)), 0.5) / COOK_SECONDS
	if float(p["cooking"]) < 1.0:
		return false
	var made: StringName = &""
	var metal := ""
	var molten := HazoStamping.cooks_into(p["slots"][ci], cook_rate(p), Net.alloys.seed)
	if not molten.is_empty():
		made = molten["id"]
		metal = str(molten["m"])
	else:
		made = COOK[p["slots"][ci]["id"]]
	var oi := _room_for(p, "cooked", made, metal)
	if oi < 0:
		p["cooking"] = 1.0
		return false
	p["cooking"] = 0.0
	var s: Dictionary = p["slots"][ci]
	s["n"] = int(s["n"]) - 1
	if int(s["n"]) <= 0:
		p["slots"][ci] = {}
	if p["slots"][oi].is_empty():
		p["slots"][oi] = {"id": made, "n": 1}
		if metal != "":
			p["slots"][oi]["m"] = metal
	else:
		p["slots"][oi]["n"] = int(p["slots"][oi]["n"]) + 1
	if HazoStamping.is_molten(made):
		p["slots"][oi]["h"] = HazoGuns.MOLTEN_SECONDS
	return true

static func cook_rate(p: Dictionary) -> float:
	return float(TYPES.get(p["type"], {}).get("cook", 0.0)) * maxf(float(p.get("fuel_heat", 0.0)), 0.5)

static func mix(p: Dictionary) -> String:
	var ids := []
	var roles := roles_of(p.get("type", &""))
	var slots: Array = p.get("slots", [])
	for i in roles.size():
		if roles[i] != "nugget":
			continue
		if i >= slots.size() or slots[i].is_empty():
			return ""
		ids.append(slots[i]["id"])
	return HazoAlloys.key_of_items(ids)

static func alloy_rate(p: Dictionary) -> float:
	if not bool(p.get("lit", false)) or not can_melt(p) or not cast_fuel(p):
		return 0.0
	var key := mix(p)
	if key == "":
		return 0.0
	var r := float(TYPES[p["type"]]["heat"]) * float(p.get("fuel_heat", 0.0))
	return r if r >= HazoAlloys.heat_needed(key, Net.alloys.seed) else 0.0

static func _alloy(p: Dictionary, dt: float) -> bool:
	var r := alloy_rate(p)
	if r <= 0.0:
		p["alloying"] = 0.0
		return false
	p["alloying"] = float(p.get("alloying", 0.0)) + dt * r / MELT_SECONDS
	if float(p["alloying"]) < 1.0:
		return false
	var key := mix(p)
	if not _fits_out(p, 1, &"ingot", key):
		p["alloying"] = 1.0
		return false
	p["alloying"] = 0.0
	var roles := roles_of(p["type"])
	for i in roles.size():
		if roles[i] == "nugget":
			var s: Dictionary = p["slots"][i]
			s["n"] = int(s["n"]) - 1
			if int(s["n"]) <= 0:
				p["slots"][i] = {}
	_put_out(p, 1, &"ingot", key)
	return true

static func _room_for(p: Dictionary, role: String, id: StringName, metal := "") -> int:
	var roles := roles_of(p["type"])
	for want_empty in [false, true]:
		for i in roles.size():
			if roles[i] != role or i >= p["slots"].size():
				continue
			var s: Dictionary = p["slots"][i]
			if want_empty and s.is_empty():
				return i
			if not want_empty and not s.is_empty() and s["id"] == id \
					and str(s.get("m", "")) == metal and int(s["n"]) < HazoItems.max_stack(id):
				return i
	return -1

static func _melt_one(p: Dictionary, mi: int, worth: float) -> bool:
	var pool := float(p.get("pool", 0.0)) + worth
	var whole := int(floor(pool + 0.0001))
	if whole > 0 and not _fits_out(p, whole):
		return false
	var s: Dictionary = p["slots"][mi]
	s["n"] = int(s["n"]) - 1
	if int(s["n"]) <= 0:
		p["slots"][mi] = {}
	if whole > 0:
		_put_out(p, whole)
	p["pool"] = pool - whole
	return true

static func _fits_out(p: Dictionary, n: int, id: StringName = &"scrap_ingot", metal := "") -> bool:
	var room := 0
	var want := {"id": id, "m": metal} if metal != "" else {"id": id}
	var roles := roles_of(p["type"])
	for i in roles.size():
		if roles[i] != "out":
			continue
		var s: Dictionary = p["slots"][i]
		if s.is_empty():
			room += HazoItems.max_stack(id)
		elif HazoInventory.same(s, want):
			room += HazoItems.max_stack(id) - int(s["n"])
	return room >= n

static func _put_out(p: Dictionary, n: int, id: StringName = &"scrap_ingot", metal := "") -> void:
	var want := {"id": id, "m": metal} if metal != "" else {"id": id}
	var roles := roles_of(p["type"])
	for want_empty in [false, true]:
		for i in roles.size():
			if n <= 0 or roles[i] != "out":
				continue
			var s: Dictionary = p["slots"][i]
			if not want_empty and HazoInventory.same(s, want):
				var add := mini(n, HazoItems.max_stack(id) - int(s["n"]))
				s["n"] = int(s["n"]) + add
				n -= add
			elif want_empty and s.is_empty():
				p["slots"][i] = want.duplicate()
				p["slots"][i]["n"] = n
				n = 0

static func _take_fuel(p: Dictionary) -> bool:
	var i := _first(p, "fuel")
	if i < 0:
		return false
	var s: Dictionary = p["slots"][i]
	var f: Dictionary = fuel_of(s["id"])
	s["n"] = int(s["n"]) - 1
	if int(s["n"]) <= 0:
		p["slots"][i] = {}
	p["burn"] = float(f["burn"])
	p["fuel_heat"] = float(f["heat"])
	p["fuel"] = s["id"]
	return true

static func _first(p: Dictionary, role: String) -> int:
	var roles := roles_of(p["type"])
	var slots: Array = p.get("slots", [])
	for i in roles.size():
		if roles[i] != role or i >= slots.size() or slots[i].is_empty():
			continue
		var id: StringName = slots[i]["id"]
		if (role == "fuel" and is_fuel(id)) or (role == "metal" and METAL.has(id)) \
				or (role == "cook" and (COOK.has(id) or _melts(p, slots[i]))):
			return i
	return -1

static func _melts(p: Dictionary, s: Dictionary) -> bool:
	return not HazoStamping.cooks_into(s, cook_rate(p), Net.alloys.seed).is_empty()

static func feed(p: Dictionary, id: StringName, n: int) -> int:
	if p.get("type", &"") != &"campfire" or n <= 0:
		return n
	if is_fuel(id):
		return _add_fuel(p, id, n)
	var amount := HazoItems.mass(id) * float(n)
	var into := StringName()
	var fi := _first(p, "fuel")
	if fi >= 0:
		into = p["slots"][fi]["id"]
	if into != &"":
		_add_fuel(p, into, roundi(amount))
	elif bool(p.get("lit", false)) and not StringName(p.get("fuel", &"")).is_empty():
		p["burn"] = float(p.get("burn", 0.0)) \
				+ amount * float(fuel_of(StringName(p["fuel"])).get("burn", 0.0))
	return 0

static func _add_fuel(p: Dictionary, id: StringName, n: int) -> int:
	var roles := roles_of(p["type"])
	var slots: Array = p["slots"]
	var cap := HazoItems.max_stack(id)
	for pass_ in 2:
		for i in roles.size():
			if n <= 0:
				return 0
			if roles[i] != "fuel" or i >= slots.size():
				continue
			var s: Dictionary = slots[i]
			if pass_ == 0 and not s.is_empty() and StringName(s["id"]) == id:
				var room := cap - int(s["n"])
				var put := mini(room, n)
				s["n"] = int(s["n"]) + put
				n -= put
			elif pass_ == 1 and s.is_empty():
				var put := mini(cap, n)
				slots[i] = {"id": id, "n": put}
				n -= put
	return n
