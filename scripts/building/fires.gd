class_name HazoFires
extends RefCounted

const FUEL := {
	&"wood": {"burn": 30.0, "heat": 1.0},
	&"fiber": {"burn": 8.0, "heat": 0.5},
}

const METAL := {
	&"scrap_sheet": 1.0, &"rusty_parts": 1.0, &"gear": 1.0, &"pipe": 1.0,
	&"scrap_blade": 1.0, &"blade": 1.0, &"assorted_metals": 1.0, &"nails": 0.25,
}

const MELT_SECONDS := 20.0

const TYPES := {
	&"campfire": {"heat": 1.0, "crucible": true,
			"slots": ["fuel", "fuel", "crucible", "metal", "metal", "metal", "out", "out", "out"]},
	&"crude_stove": {"heat": 2.0, "crucible": false,
			"slots": ["fuel", "fuel", "fuel", "metal", "metal", "metal", "out", "out", "out"]},
	&"scrap_stove": {"heat": 0.0, "crucible": false,
			"slots": ["fuel", "fuel", "fuel"]},
}

const HINTS := {"fuel": "fuel", "crucible": "crucible", "metal": "metal", "out": "ingots"}

static func is_fire(type: StringName) -> bool:
	return TYPES.has(type)

static func fresh(type: StringName) -> Dictionary:
	var slots := []
	for _r in TYPES[type]["slots"]:
		slots.append({})
	return {"slots": slots, "lit": false, "burn": 0.0, "fuel_heat": 0.0, "melt": 0.0, "pool": 0.0}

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
			return FUEL.has(id)
		"crucible":
			return id == &"crucible"
		"metal":
			return METAL.has(id)
	return false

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
	if not bool(p.get("lit", false)) or not can_melt(p) or _first(p, "metal") < 0:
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
	p["burn"] = float(p.get("burn", 0.0)) - dt
	if float(p["burn"]) <= 0.0:
		changed = true
		if not _take_fuel(p):
			p["lit"] = false
			p["burn"] = 0.0
			p["fuel_heat"] = 0.0
	return changed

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

static func _fits_out(p: Dictionary, n: int) -> bool:
	var room := 0
	var roles := roles_of(p["type"])
	for i in roles.size():
		if roles[i] != "out":
			continue
		var s: Dictionary = p["slots"][i]
		if s.is_empty():
			room += HazoItems.max_stack(&"scrap_ingot")
		elif s["id"] == &"scrap_ingot":
			room += HazoItems.max_stack(&"scrap_ingot") - int(s["n"])
	return room >= n

static func _put_out(p: Dictionary, n: int) -> void:
	var roles := roles_of(p["type"])
	for want_empty in [false, true]:
		for i in roles.size():
			if n <= 0 or roles[i] != "out":
				continue
			var s: Dictionary = p["slots"][i]
			if not want_empty and not s.is_empty() and s["id"] == &"scrap_ingot":
				var add := mini(n, HazoItems.max_stack(&"scrap_ingot") - int(s["n"]))
				s["n"] = int(s["n"]) + add
				n -= add
			elif want_empty and s.is_empty():
				p["slots"][i] = {"id": &"scrap_ingot", "n": n}
				n = 0

static func _take_fuel(p: Dictionary) -> bool:
	var i := _first(p, "fuel")
	if i < 0:
		return false
	var s: Dictionary = p["slots"][i]
	var f: Dictionary = FUEL[s["id"]]
	s["n"] = int(s["n"]) - 1
	if int(s["n"]) <= 0:
		p["slots"][i] = {}
	p["burn"] = float(f["burn"])
	p["fuel_heat"] = float(f["heat"])
	return true

static func _first(p: Dictionary, role: String) -> int:
	var roles := roles_of(p["type"])
	var slots: Array = p.get("slots", [])
	for i in roles.size():
		if roles[i] != role or i >= slots.size() or slots[i].is_empty():
			continue
		var id: StringName = slots[i]["id"]
		if (role == "fuel" and FUEL.has(id)) or (role == "metal" and METAL.has(id)):
			return i
	return -1
