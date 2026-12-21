class_name HazoGuns
extends RefCounted

const K := HazoItems.Kind

const ARMOR_WEAK := 2.5
const MOLTEN_SECONDS := 240.0
const NUGGETS_PER := 6
const JAM_WORN := 3.0
const JAM_CLEAR := 0.8
const RELOAD_ACT := {"act": "reload", "cd": 0.2, "st": 0.0}
const AIM_KICK := 0.7
const AIM_SWAY := 0.4

const C_GUN := Color(0.30, 0.31, 0.33)
const C_LEAD := Color(0.42, 0.44, 0.50)
const C_SULFUR := Color(0.88, 0.80, 0.22)
const C_POWDER := Color(0.18, 0.17, 0.17)
const C_MOLTEN := Color(1.0, 0.55, 0.18)
const C_BRONZE := Color(0.70, 0.46, 0.20)
const C_BRASS := Color(0.84, 0.68, 0.30)
const C_COPPER := Color(0.74, 0.40, 0.24)
const C_IRON := Color(0.42, 0.43, 0.45)
const C_ALU := Color(0.80, 0.82, 0.86)
const C_POLY := Color(0.16, 0.17, 0.16)
const C_LENS := Color(0.55, 0.78, 0.92)
const C_SHELL := Color(0.18, 0.30, 0.62)
const C_CAST_DARK := Color(0.26, 0.27, 0.29)

const GUNS := {
	&"zipper": {"ammo": &"crude_pellets", "feeds": [&"l12_magazine"], "per_shot": 1, "pellets": 1, "aim_spread": 0.4,
		"fire": {"act": "fire", "cd": 0.085, "st": 0.0, "dmg": 8.0, "speed": 80.0, "spread": 2.4,
			"near": 18.0, "far": 60.0, "fmin": 0.4, "kick": 1.4, "sway": 1.2, "wear": 1.0,
			"jam": 0.012, "wound": "cut", "knock": 0.4},
		"swap": 1.8},
	&"sprayer": {"ammo": &"crude_pellets", "cap": 4, "per_shot": 2, "pellets": 1, "burst": true, "aim_spread": 0.5,
		"fire": {"act": "fire", "cd": 0.42, "st": 0.0, "semi": true, "dmg": 13.0, "speed": 70.0,
			"spread": 1.0, "burst_gap": 0.07, "near": 14.0, "far": 45.0, "fmin": 0.4, "kick": 3.4,
			"sway": 0.6, "wear": 1.0, "jam": 0.006, "smoke": true, "wound": "cut", "knock": 0.8},
		"per_round": 0.35},
	&"splitter_gun": {"ammo": &"crude_shells", "cap": 1, "per_shot": 1, "pellets": 9, "aim_spread": 1.0,
		"fire": {"act": "fire", "cd": 0.5, "st": 0.0, "semi": true, "dmg": 11.0, "speed": 55.0,
			"spread": 9.0, "near": 3.0, "far": 12.0, "fmin": 0.0, "kick": 5.5, "sway": 1.5,
			"wear": 2.0, "jam": 0.0008, "wound": "medium", "knock": 1.2},
		"per_round": 2.4},
	&"conductor": {"ammo": ROUNDS, "feeds": [&"i8_magazine"], "per_shot": 1, "pellets": 1, "aim_spread": 0.2,
		"draw": 0.6, "aim_fov": 0.6,
		"fire": {"act": "fire", "cd": 0.62, "st": 0.0, "semi": true, "dmg": 34.0, "speed": 150.0,
			"spread": 1.6, "near": 30.0, "far": 100.0, "fmin": 0.55, "kick": 4.2, "sway": 0.8,
			"wear": 1.0, "jam": 0.004, "wound": "medium", "knock": 0.9},
		"swap": 2.0},
	&"ticker": {"ammo": ROUNDS, "feeds": [&"i8_magazine"], "per_shot": 1, "pellets": 1, "aim_spread": 0.45,
		"draw": 0.3,
		"fire": {"act": "fire", "cd": 0.2, "st": 0.0, "semi": true, "dmg": 17.0, "speed": 110.0,
			"spread": 1.4, "near": 12.0, "far": 50.0, "fmin": 0.45, "kick": 2.2, "sway": 0.7,
			"wear": 1.0, "jam": 0.005, "wound": "cut", "knock": 0.5},
		"swap": 1.4},
	&"tagger": {"ammo": [&"assault_rounds"], "cap": 5, "per_shot": 1, "pellets": 1, "aim_spread": 0.02,
		"draw": 0.9, "aim_fov": 0.25,
		"fire": {"act": "fire", "cd": 1.5, "st": 0.0, "semi": true, "dmg": 52.0, "speed": 240.0,
			"spread": 4.0, "near": 60.0, "far": 240.0, "fmin": 0.7, "kick": 7.5, "sway": 1.2,
			"wear": 1.5, "jam": 0.003, "wound": "deep", "knock": 1.4},
		"per_round": 0.55},
	&"blaster": {"ammo": ROUNDS, "feeds": [&"s6_cylinder"], "per_shot": 1, "pellets": 1, "aim_spread": 0.3,
		"draw": 0.4,
		"fire": {"act": "fire", "cd": 0.34, "st": 0.0, "semi": true, "dmg": 29.0, "speed": 130.0,
			"spread": 1.2, "near": 18.0, "far": 70.0, "fmin": 0.5, "kick": 4.8, "sway": 1.3,
			"wear": 1.0, "jam": 0.0015, "wound": "medium", "knock": 1.0},
		"swap": 0.9, "load_fitted": 0.3},
	&"shredder": {"ammo": [&"standard_shells"], "cap": 2, "per_shot": 1, "pellets": 9, "aim_spread": 0.85,
		"draw": 0.05,
		"fire": {"act": "fire", "cd": 0.38, "st": 0.0, "semi": true, "dmg": 13.0, "speed": 70.0,
			"spread": 8.0, "near": 3.0, "far": 10.0, "fmin": 0.0, "kick": 6.0, "sway": 1.6,
			"wear": 1.5, "jam": 0.0008, "wound": "deep", "knock": 1.6},
		"per_round": 0.5},
	&"dictator": {"ammo": ROUNDS, "feeds": [&"b15_magazine"], "per_shot": 3, "pellets": 1, "burst": true,
		"partial": true, "aim_spread": 0.35, "draw": 0.7,
		"fire": {"act": "fire", "cd": 0.45, "st": 0.0, "semi": true, "dmg": 20.0, "speed": 150.0,
			"spread": 1.1, "burst_gap": 0.075, "near": 25.0, "far": 90.0, "fmin": 0.5, "kick": 1.7,
			"sway": 0.6, "wear": 1.0, "jam": 0.002, "wound": "medium", "knock": 0.6},
		"swap": 1.9},
}

const ROUNDS := [&"defense_rounds", &"assault_rounds"]

const MAGS := {
	&"l12_magazine": {"cap": 12, "ammo": &"crude_pellets", "per_round": 0.25},
	&"i8_magazine": {"cap": 8, "ammo": ROUNDS, "per_round": 0.3},
	&"s6_cylinder": {"cap": 6, "ammo": ROUNDS, "per_round": 0.25},
	&"b15_magazine": {"cap": 15, "ammo": ROUNDS, "per_round": 0.25},
}

static func is_gun(id: StringName) -> bool:
	return GUNS.has(id)

static func is_mag(id: StringName) -> bool:
	return MAGS.has(id)

static func gun(id: StringName) -> Dictionary:
	return GUNS.get(id, {})

static func capacity(s: Dictionary) -> int:
	var id: StringName = s.get("id", &"")
	if MAGS.has(id):
		return int(MAGS[id]["cap"])
	var g := gun(id)
	if g.has("cap"):
		return int(g["cap"])
	var f := StringName(str(s.get("f", "")))
	return int(MAGS.get(f, {}).get("cap", 0))

static func loaded(s: Dictionary) -> int:
	return int(s.get("a", 0))

static func _set_loaded(s: Dictionary, n: int) -> void:
	if n > 0:
		s["a"] = n
	else:
		s.erase("a")
		s.erase("r")

static func spend(s: Dictionary, n: int) -> void:
	_set_loaded(s, loaded(s) - n)

static func per_shot_now(s: Dictionary) -> int:
	var g := gun(s.get("id", &""))
	var per := int(g.get("per_shot", 1))
	return mini(per, loaded(s)) if bool(g.get("partial", false)) else per

static func _has_mag(s: Dictionary) -> bool:
	return MAGS.has(StringName(str(s.get("f", ""))))

static func ready_to_fire(s: Dictionary) -> bool:
	if s.is_empty() or not is_gun(s["id"]) or s.has("j"):
		return false
	var g := gun(s["id"])
	return loaded(s) >= (1 if bool(g.get("partial", false)) else int(g.get("per_shot", 1)))

static func jam_chance(s: Dictionary) -> float:
	var g := gun(s["id"])
	var base := float(g["fire"].get("jam", 0.0))
	var full := float(HazoItems.def(s["id"]).get("dur", 0.0))
	var worn := 0.0 if full <= 0.0 else clampf(1.0 - float(s.get("d", full)) / full, 0.0, 1.0)
	return base * (1.0 + JAM_WORN * worn)

static func falloff(dist: float, near: float, far: float, fmin: float) -> float:
	if dist <= near or far <= near:
		return 1.0
	return lerpf(1.0, fmin, clampf((dist - near) / (far - near), 0.0, 1.0))

static func ammo_of(x: Dictionary) -> Array:
	var a = x.get("ammo", [])
	return a if a is Array else [a]

static func kind_of(st: Dictionary) -> String:
	return "%s|%s" % [st["id"], st.get("m", "")]

static func kind_id(kind: String) -> StringName:
	return StringName(kind.get_slice("|", 0))

static func kind_metal(kind: String) -> String:
	return kind.get_slice("|", 1) if kind.contains("|") else ""

static func loaded_kind(s: Dictionary, accepts: Array) -> String:
	if s.has("r"):
		return str(s["r"])
	if loaded(s) > 0 and accepts.size() == 1:
		return "%s|" % accepts[0]
	return ""

static func _count_kind(inv: HazoInventory, kind: String) -> int:
	var n := 0
	for a in [inv.hotbar, inv.bag]:
		for st in a:
			if not st.is_empty() and kind_of(st) == kind:
				n += int(st["n"])
	return n

static func _take_kind(inv: HazoInventory, kind: String, want: int) -> int:
	var took := 0
	for a in [inv.hotbar, inv.bag]:
		for i in (a as Array).size():
			var st: Dictionary = a[i]
			if took >= want or st.is_empty() or kind_of(st) != kind:
				continue
			var k := mini(want - took, int(st["n"]))
			st["n"] = int(st["n"]) - k
			took += k
			if int(st["n"]) <= 0:
				a[i] = {}
	if took > 0:
		inv.changed.emit()
	return took

static func _next_kind(inv: HazoInventory, s: Dictionary, accepts: Array) -> String:
	if loaded(s) > 0:
		var cur := loaded_kind(s, accepts)
		return cur if _count_kind(inv, cur) > 0 else ""
	for a in [inv.hotbar, inv.bag]:
		for st in a:
			if not st.is_empty() and accepts.has(st["id"]):
				return kind_of(st)
	return ""

static func _fill(inv: HazoInventory, s: Dictionary, accepts: Array, cap: int) -> Array:
	var k := _next_kind(inv, s, accepts)
	if k == "":
		return ["", 0]
	return [k, clampi(_count_kind(inv, k), 0, maxi(0, cap - loaded(s)))]

static func _load_into(inv: HazoInventory, s: Dictionary, accepts: Array, cap: int) -> bool:
	var f := _fill(inv, s, accepts, cap)
	if int(f[1]) <= 0:
		return false
	var took := _take_kind(inv, str(f[0]), int(f[1]))
	if took <= 0:
		return false
	_set_loaded(s, loaded(s) + took)
	s["r"] = str(f[0])
	return true

static func round_mods(kind: String, seed: int) -> Dictionary:
	var m := kind_metal(kind)
	if m.is_empty():
		return {}
	return HazoStamping.round_stats(kind_id(kind), m, seed)

static func _best_mag(inv: HazoInventory, g: Dictionary) -> Array:
	var best := []
	var most := -1
	var ties := 0
	for a in [inv.hotbar, inv.bag]:
		for i in (a as Array).size():
			var m: Dictionary = a[i]
			if m.is_empty() or not (g["feeds"] as Array).has(m["id"]):
				continue
			var n := loaded(m)
			if n > most:
				best = [a, i]
				most = n
				ties = 1
			elif n == most:
				ties += 1
				if randi() % ties == 0:
					best = [a, i]
	return best

static func _swap_from(inv: HazoInventory, s: Dictionary, g: Dictionary) -> Array:
	var b := _best_mag(inv, g)
	if b.is_empty():
		return []
	var m: Dictionary = b[0][b[1]]
	return b if not _has_mag(s) or loaded(m) > loaded(s) else []

static func _fitted_ammo(s: Dictionary) -> Array:
	return ammo_of(MAGS.get(StringName(str(s.get("f", ""))), {}))

static func reload_time(inv: HazoInventory, s: Dictionary) -> float:
	var g := gun(s.get("id", &""))
	if g.is_empty():
		return 0.0
	var t := 0.0
	if g.has("feeds"):
		if not _swap_from(inv, s, g).is_empty():
			t = float(g["swap"])
		elif g.has("load_fitted") and _has_mag(s):
			t = float(g["load_fitted"]) * int(_fill(inv, s, _fitted_ammo(s), capacity(s))[1])
	else:
		t = float(g["per_round"]) * int(_fill(inv, s, ammo_of(g), capacity(s))[1])
	if t <= 0.0 and s.has("j"):
		t = JAM_CLEAR
	return t

static func reload_gun(inv: HazoInventory, s: Dictionary) -> bool:
	var g := gun(s.get("id", &""))
	if g.is_empty():
		return false
	var changed := s.has("j")
	s.erase("j")
	if g.has("feeds"):
		var b := _swap_from(inv, s, g)
		if b.is_empty():
			if g.has("load_fitted") and _has_mag(s):
				return _load_into(inv, s, _fitted_ammo(s), capacity(s)) or changed
			return changed
		var m: Dictionary = b[0][b[1]]
		var out := {}
		if _has_mag(s):
			out = {"id": StringName(str(s["f"])), "n": 1}
			_set_loaded(out, loaded(s))
			if loaded(s) > 0 and s.has("r"):
				out["r"] = s["r"]
		b[0][b[1]] = out
		s["f"] = str(m["id"])
		_set_loaded(s, loaded(m))
		if loaded(m) > 0 and m.has("r"):
			s["r"] = m["r"]
		return true
	return _load_into(inv, s, ammo_of(g), capacity(s)) or changed

static func load_time(inv: HazoInventory, m: Dictionary) -> float:
	var mag: Dictionary = MAGS.get(m.get("id", &""), {})
	if mag.is_empty():
		return 0.0
	return float(mag["per_round"]) * int(_fill(inv, m, ammo_of(mag), int(mag["cap"]))[1])

static func load_mag(inv: HazoInventory, m: Dictionary) -> bool:
	var mag: Dictionary = MAGS.get(m.get("id", &""), {})
	if mag.is_empty():
		return false
	return _load_into(inv, m, ammo_of(mag), int(mag["cap"]))

static func info(s: Dictionary) -> String:
	var what := ""
	var kind := str(s.get("r", ""))
	if loaded(s) > 0 and kind != "":
		what = " " + HazoItems.display_name(kind_id(kind))
	if is_mag(s["id"]):
		return "Loaded %d / %d%s." % [loaded(s), capacity(s), what]
	var g := gun(s["id"])
	if g.has("feeds") and capacity(s) <= 0:
		return "No magazine."
	var t := "Loaded %d / %d%s" % [loaded(s), capacity(s), what]
	if s.has("j"):
		t += ", jammed"
	return t + "."

static func is_lead_ingot(s: Dictionary) -> bool:
	return not s.is_empty() and s["id"] == &"ingot" and str(s.get("m", "")) == "lead6"

static func cool(slots: Array, dt: float) -> bool:
	var changed := false
	for i in slots.size():
		var s: Dictionary = slots[i]
		if s.is_empty() or not HazoStamping.is_molten(s["id"]):
			continue
		var h := float(s.get("h", MOLTEN_SECONDS)) - dt
		if h > 0.0:
			s["h"] = h
			continue
		slots[i] = HazoStamping.cooled(s)
		changed = true
	return changed

static func _gun_def(name: String, parts: Array, size: float, dur: float, grip: float) -> Dictionary:
	return {"name": name, "kind": K.WEAPON, "stack": 1, "size": size, "grip": grip,
			"class": "ranged", "block": 0.0, "dur": dur, "parts": parts}

static func defs() -> Dictionary:
	var out := {
		&"sulfur": {"name": "Sulfur", "kind": K.RESOURCE, "stack": 64, "size": 0.14,
			"parts": [{"shape": "box", "size": Vector3(0.07, 0.055, 0.065), "rot": Vector3(10, 30, 6), "color": C_SULFUR, "emit": 0.1},
				{"shape": "box", "size": Vector3(0.045, 0.04, 0.045), "at": Vector3(0.04, -0.01, 0.025), "rot": Vector3(-12, 55, 18), "color": C_SULFUR * 0.85}]},
		&"sulfur_powder": {"name": "Sulfur Powder", "kind": K.RESOURCE, "stack": 64, "size": 0.14,
			"parts": _pile(C_SULFUR)},
		&"gunpowder": {"name": "Gunpowder", "kind": K.RESOURCE, "stack": 64, "size": 0.14,
			"parts": _pile(C_POWDER)},
		&"molten_lead": {"name": "Molten Lead", "kind": K.RESOURCE, "stack": 8, "size": 0.16,
			"parts": [{"shape": "cyl", "r": 0.06, "h": 0.05, "color": HazoItems.C_STONE * 0.8},
				{"shape": "cyl", "r": 0.05, "h": 0.01, "at": Vector3(0, 0.025, 0), "color": C_MOLTEN, "emit": 0.9}]},
		&"basic_gun_parts": {"name": "Basic Gun Parts", "kind": K.RESOURCE, "stack": 16, "size": 0.22,
			"parts": [{"shape": "box", "size": Vector3(0.14, 0.035, 0.04), "color": C_GUN},
				{"shape": "cyl", "r": 0.012, "h": 0.12, "at": Vector3(0, 0.03, 0.0), "rot": Vector3(0, 0, 90), "color": HazoScrap.C_SCRAP},
				{"shape": "box", "size": Vector3(0.03, 0.06, 0.03), "at": Vector3(-0.05, -0.03, 0.0), "rot": Vector3(0, 0, 15), "color": C_GUN * 0.8}]},
		&"l12_magazine": {"name": "L12 Magazine", "kind": K.USABLE, "stack": 1, "size": 0.3,
			"parts": [{"shape": "cyl", "r": 0.016, "h": 0.3, "color": HazoScrap.C_SCRAP},
				{"shape": "box", "size": Vector3(0.03, 0.04, 0.03), "at": Vector3(0, -0.15, 0.0), "color": C_GUN}]},
		&"crude_pellets": {"name": "Crude Pellets", "kind": K.RESOURCE, "stack": 96, "size": 0.1,
			"parts": [{"shape": "ball", "r": 0.012, "color": C_LEAD},
				{"shape": "ball", "r": 0.012, "at": Vector3(0.022, -0.004, 0.006), "color": C_LEAD * 0.9},
				{"shape": "ball", "r": 0.012, "at": Vector3(0.008, -0.004, 0.022), "color": C_LEAD * 1.1}]},
		&"crude_shells": {"name": "Crude Shells", "kind": K.RESOURCE, "stack": 32, "size": 0.12,
			"parts": [{"shape": "cyl", "r": 0.016, "h": 0.06, "color": Color(0.62, 0.22, 0.16)},
				{"shape": "cyl", "r": 0.017, "h": 0.016, "at": Vector3(0, -0.035, 0), "color": HazoItems.C_WOOD_LIGHT}]},
		&"zipper": _gun_def("Zipper", _zipper_parts(), 0.5, 220.0, 0.12),
		&"sprayer": _gun_def("Sprayer", _sprayer_parts(), 0.55, 320.0, 0.1),
		&"splitter_gun": _gun_def("Splitter", _splitter_parts(), 0.95, 300.0, 0.14),
		&"conductor": _gun_def("Conductor", _conductor_parts(), 0.9, 420.0, 0.16),
		&"ticker": _gun_def("Ticker", _ticker_parts(), 0.3, 380.0, 0.08),
		&"tagger": _gun_def("Tagger", _tagger_parts(), 1.15, 300.0, 0.2),
		&"blaster": _gun_def("Blaster", _blaster_parts(), 0.4, 460.0, 0.1),
		&"shredder": _gun_def("Shredder", _shredder_parts(), 0.5, 320.0, 0.1),
		&"dictator": _gun_def("Dictator", _dictator_parts(), 0.8, 500.0, 0.06),
		&"i8_magazine": {"name": "I8 Magazine", "kind": K.USABLE, "stack": 1, "size": 0.16,
			"parts": [{"shape": "box", "size": Vector3(0.028, 0.13, 0.045), "color": C_IRON * 0.7},
				{"shape": "box", "size": Vector3(0.034, 0.012, 0.05), "at": Vector3(0, -0.068, 0), "color": C_IRON},
				{"shape": "box", "size": Vector3(0.02, 0.012, 0.03), "at": Vector3(0, 0.07, 0), "color": C_BRASS}]},
		&"s6_cylinder": {"name": "S6 Cylinder", "kind": K.USABLE, "stack": 1, "size": 0.1,
			"parts": [{"shape": "cyl", "r": 0.036, "h": 0.07, "color": C_CAST_DARK},
				{"shape": "ring", "r": 0.036, "t": 0.006, "at": Vector3(0, 0.03, 0), "color": HazoScrap.C_STEEL},
				{"shape": "cyl", "r": 0.008, "h": 0.09, "color": HazoScrap.C_STEEL}] + _chambers()},
		&"b15_magazine": {"name": "B15 Magazine", "kind": K.USABLE, "stack": 1, "size": 0.2,
			"parts": [{"shape": "box", "size": Vector3(0.028, 0.09, 0.05), "at": Vector3(0, 0.045, 0), "color": C_POLY},
				{"shape": "box", "size": Vector3(0.028, 0.09, 0.05), "at": Vector3(0.012, -0.04, 0), "rot": Vector3(0, 0, 14), "color": C_POLY},
				{"shape": "box", "size": Vector3(0.034, 0.012, 0.056), "at": Vector3(0.024, -0.088, 0), "rot": Vector3(0, 0, 14), "color": C_IRON}]},
		&"standard_shells": {"name": "Standard Shells", "kind": K.RESOURCE, "stack": 32, "size": 0.12,
			"parts": [{"shape": "cyl", "r": 0.016, "h": 0.06, "color": C_SHELL},
				{"shape": "cyl", "r": 0.017, "h": 0.016, "at": Vector3(0, -0.035, 0), "color": C_BRASS}]},
		&"lens": {"name": "Lens", "kind": K.RESOURCE, "stack": 16, "size": 0.1,
			"parts": [{"shape": "cyl", "r": 0.04, "h": 0.012, "rot": Vector3(90, 0, 0), "color": C_LENS, "emit": 0.25},
				{"shape": "ring", "r": 0.04, "t": 0.005, "rot": Vector3(90, 0, 0), "color": C_IRON}]},
	}
	for id in GUNS:
		out[id]["use"] = {"primary": GUNS[id]["fire"],
				"secondary": {"act": "aim", "cd": 0.0, "st": 0.0}}
	for id in MAGS:
		out[id]["use"] = {"secondary": {"act": "load_mag", "cd": 0.2, "st": 0.0}}
	return out

static func _pile(col: Color) -> Array:
	return [{"shape": "ball", "r": 0.045, "at": Vector3(0, -0.015, 0), "color": col},
		{"shape": "ball", "r": 0.03, "at": Vector3(0.03, -0.02, 0.01), "color": col * 0.9},
		{"shape": "ball", "r": 0.028, "at": Vector3(-0.025, -0.022, -0.012), "color": col * 1.1}]

static func _zipper_parts() -> Array:
	return [{"shape": "cyl", "r": 0.016, "h": 0.42, "at": Vector3(0, 0.12, 0), "color": C_GUN},
		{"shape": "box", "size": Vector3(0.06, 0.16, 0.045), "at": Vector3(0.0, -0.06, 0), "color": HazoScrap.C_SCRAP},
		{"shape": "box", "size": Vector3(0.12, 0.05, 0.04), "at": Vector3(0.08, -0.11, 0), "rot": Vector3(0, 0, -15), "color": HazoScrap.C_GRIP},
		{"shape": "cyl", "r": 0.012, "h": 0.28, "at": Vector3(0.035, 0.12, 0), "color": HazoScrap.C_SCRAP * 0.85},
		{"shape": "box", "size": Vector3(0.03, 0.03, 0.012), "at": Vector3(0.045, -0.02, 0), "color": C_GUN}]

static func _sprayer_parts() -> Array:
	return [{"shape": "cyl", "r": 0.024, "h": 0.32, "at": Vector3(0, 0.1, 0), "color": C_GUN},
		{"shape": "box", "size": Vector3(0.08, 0.2, 0.07), "at": Vector3(0.0, -0.07, 0), "color": HazoScrap.C_SCRAP},
		{"shape": "box", "size": Vector3(0.13, 0.06, 0.05), "at": Vector3(0.09, -0.14, 0), "rot": Vector3(0, 0, -12), "color": HazoScrap.C_GRIP},
		{"shape": "box", "size": Vector3(0.012, 0.06, 0.05), "at": Vector3(-0.045, -0.02, 0), "color": HazoScrap.C_CAST},
		{"shape": "box", "size": Vector3(0.03, 0.03, 0.012), "at": Vector3(0.05, -0.09, 0), "color": C_GUN}]

static func _splitter_parts() -> Array:
	return [{"shape": "cyl", "r": 0.02, "h": 0.55, "at": Vector3(0, 0.2, -0.021), "color": C_GUN},
		{"shape": "cyl", "r": 0.02, "h": 0.55, "at": Vector3(0, 0.2, 0.021), "color": C_GUN},
		{"shape": "box", "size": Vector3(0.05, 0.1, 0.07), "at": Vector3(0.0, -0.11, 0), "color": HazoScrap.C_SCRAP},
		{"shape": "cyl", "r": 0.012, "h": 0.08, "at": Vector3(0, -0.07, 0), "rot": Vector3(90, 0, 0), "color": HazoScrap.C_CAST},
		{"shape": "box", "size": Vector3(0.07, 0.3, 0.05), "at": Vector3(0.04, -0.3, 0), "rot": Vector3(0, 0, 10), "color": HazoItems.C_WOOD},
		{"shape": "box", "size": Vector3(0.03, 0.03, 0.012), "at": Vector3(0.04, -0.13, 0), "color": C_GUN}]

static func _chambers() -> Array:
	var out := []
	for k in 6:
		var a := TAU * k / 6.0
		out.append({"shape": "cyl", "r": 0.008, "h": 0.004, "at": Vector3(cos(a) * 0.022, 0.036, sin(a) * 0.022),
				"color": HazoScrap.C_DARK})
	return out

static func _conductor_parts() -> Array:
	return [{"shape": "cyl", "r": 0.017, "h": 0.5, "at": Vector3(0, 0.25, 0), "color": C_BRONZE * 0.85},
		{"shape": "ring", "r": 0.02, "t": 0.007, "at": Vector3(0, 0.1, 0), "color": C_BRASS},
		{"shape": "ring", "r": 0.02, "t": 0.007, "at": Vector3(0, 0.28, 0), "color": C_BRASS},
		{"shape": "ring", "r": 0.022, "t": 0.008, "at": Vector3(0, 0.48, 0), "color": C_BRASS},
		{"shape": "cyl", "r": 0.009, "h": 0.36, "at": Vector3(0.032, 0.18, 0), "color": C_COPPER},
		{"shape": "box", "size": Vector3(0.085, 0.24, 0.06), "at": Vector3(0.0, -0.07, 0), "color": C_BRONZE},
		{"shape": "cyl", "r": 0.024, "h": 0.012, "at": Vector3(-0.02, -0.03, 0.034), "rot": Vector3(90, 0, 0), "color": C_BRASS},
		{"shape": "cyl", "r": 0.018, "h": 0.004, "at": Vector3(-0.02, -0.03, 0.041), "rot": Vector3(90, 0, 0), "color": Color(0.92, 0.9, 0.82)},
		{"shape": "cyl", "r": 0.03, "h": 0.01, "at": Vector3(0.015, -0.13, 0.032), "rot": Vector3(90, 0, 0), "color": C_BRASS * 0.9},
		{"shape": "box", "size": Vector3(0.075, 0.035, 0.03), "at": Vector3(0.075, 0.0, 0), "color": C_IRON * 0.7},
		{"shape": "box", "size": Vector3(0.12, 0.045, 0.04), "at": Vector3(0.085, -0.16, 0), "rot": Vector3(0, 0, -15), "color": HazoItems.C_WOOD_DARK},
		{"shape": "box", "size": Vector3(0.075, 0.27, 0.05), "at": Vector3(0.035, -0.33, 0), "rot": Vector3(0, 0, 8), "color": HazoItems.C_WOOD_DARK},
		{"shape": "box", "size": Vector3(0.085, 0.02, 0.055), "at": Vector3(0.05, -0.47, 0), "rot": Vector3(0, 0, 8), "color": C_BRASS}]

static func _ticker_parts() -> Array:
	return [{"shape": "box", "size": Vector3(0.045, 0.2, 0.034), "at": Vector3(0, 0.03, 0), "color": C_IRON},
		{"shape": "cyl", "r": 0.009, "h": 0.02, "at": Vector3(0, 0.135, 0), "color": HazoScrap.C_DARK},
		{"shape": "box", "size": Vector3(0.012, 0.15, 0.036), "at": Vector3(-0.02, 0.03, 0), "color": C_IRON * 0.8},
		{"shape": "box", "size": Vector3(0.12, 0.045, 0.032), "at": Vector3(0.075, -0.07, 0), "rot": Vector3(0, 0, -14), "color": HazoScrap.C_GRIP},
		{"shape": "box", "size": Vector3(0.02, 0.04, 0.03), "at": Vector3(0.135, -0.085, 0), "rot": Vector3(0, 0, -14), "color": C_IRON * 0.7},
		{"shape": "box", "size": Vector3(0.03, 0.025, 0.01), "at": Vector3(0.035, -0.02, 0), "color": HazoScrap.C_DARK}]

static func _tagger_parts() -> Array:
	return [{"shape": "cyl", "r": 0.013, "h": 0.62, "at": Vector3(0, 0.36, 0), "color": HazoScrap.C_DARK},
		{"shape": "cyl", "r": 0.02, "h": 0.05, "at": Vector3(0, 0.67, 0), "color": C_ALU * 0.7},
		{"shape": "box", "size": Vector3(0.07, 0.34, 0.05), "at": Vector3(0, -0.04, 0), "color": C_ALU},
		{"shape": "cyl", "r": 0.022, "h": 0.26, "at": Vector3(-0.07, 0.02, 0), "color": C_ALU * 0.55},
		{"shape": "cyl", "r": 0.027, "h": 0.03, "at": Vector3(-0.07, 0.15, 0), "color": C_ALU * 0.5},
		{"shape": "cyl", "r": 0.024, "h": 0.004, "at": Vector3(-0.07, 0.166, 0), "color": C_LENS, "emit": 0.3},
		{"shape": "cyl", "r": 0.024, "h": 0.03, "at": Vector3(-0.07, -0.11, 0), "color": C_ALU * 0.5},
		{"shape": "box", "size": Vector3(0.04, 0.02, 0.02), "at": Vector3(-0.045, 0.08, 0), "color": C_ALU * 0.6},
		{"shape": "box", "size": Vector3(0.04, 0.02, 0.02), "at": Vector3(-0.045, -0.06, 0), "color": C_ALU * 0.6},
		{"shape": "cyl", "r": 0.007, "h": 0.06, "at": Vector3(0.0, -0.12, 0.05), "rot": Vector3(90, 0, 0), "color": HazoScrap.C_STEEL},
		{"shape": "ball", "r": 0.012, "at": Vector3(0.0, -0.12, 0.08), "color": HazoScrap.C_DARK},
		{"shape": "box", "size": Vector3(0.05, 0.07, 0.04), "at": Vector3(0.055, -0.02, 0), "color": C_ALU * 0.75},
		{"shape": "box", "size": Vector3(0.11, 0.04, 0.035), "at": Vector3(0.08, -0.22, 0), "rot": Vector3(0, 0, -20), "color": HazoScrap.C_DARK},
		{"shape": "box", "size": Vector3(0.08, 0.34, 0.05), "at": Vector3(0.03, -0.38, 0), "rot": Vector3(0, 0, 6), "color": C_ALU * 0.85},
		{"shape": "box", "size": Vector3(0.1, 0.02, 0.055), "at": Vector3(0.05, -0.56, 0), "rot": Vector3(0, 0, 6), "color": HazoScrap.C_DARK}]

static func _blaster_parts() -> Array:
	return [{"shape": "cyl", "r": 0.014, "h": 0.2, "at": Vector3(0, 0.15, 0), "color": C_CAST_DARK},
		{"shape": "box", "size": Vector3(0.012, 0.2, 0.012), "at": Vector3(-0.016, 0.15, 0), "color": C_CAST_DARK},
		{"shape": "cyl", "r": 0.034, "h": 0.07, "at": Vector3(0, 0.01, 0), "color": HazoScrap.C_STEEL * 0.8},
		{"shape": "ring", "r": 0.034, "t": 0.005, "at": Vector3(0, 0.035, 0), "color": C_CAST_DARK},
		{"shape": "box", "size": Vector3(0.05, 0.13, 0.026), "at": Vector3(0.012, -0.01, 0), "color": C_CAST_DARK},
		{"shape": "box", "size": Vector3(0.02, 0.025, 0.012), "at": Vector3(0.0, -0.075, 0), "rot": Vector3(0, 0, 30), "color": HazoScrap.C_DARK},
		{"shape": "box", "size": Vector3(0.13, 0.05, 0.034), "at": Vector3(0.085, -0.1, 0), "rot": Vector3(0, 0, -28), "color": HazoItems.C_WOOD},
		{"shape": "box", "size": Vector3(0.03, 0.03, 0.01), "at": Vector3(0.04, -0.03, 0), "color": HazoScrap.C_DARK}]

static func _shredder_parts() -> Array:
	return [{"shape": "cyl", "r": 0.02, "h": 0.3, "at": Vector3(0, 0.12, -0.021), "color": C_CAST_DARK},
		{"shape": "cyl", "r": 0.02, "h": 0.3, "at": Vector3(0, 0.12, 0.021), "color": C_CAST_DARK},
		{"shape": "box", "size": Vector3(0.05, 0.12, 0.06), "at": Vector3(0.035, 0.08, 0), "color": HazoItems.C_WOOD_DARK},
		{"shape": "box", "size": Vector3(0.065, 0.11, 0.07), "at": Vector3(0.0, -0.07, 0), "color": HazoScrap.C_CAST},
		{"shape": "box", "size": Vector3(0.12, 0.05, 0.04), "at": Vector3(0.08, -0.14, 0), "rot": Vector3(0, 0, -22), "color": HazoItems.C_WOOD_DARK},
		{"shape": "box", "size": Vector3(0.03, 0.03, 0.012), "at": Vector3(0.045, -0.08, 0), "color": HazoScrap.C_DARK}]

static func _dictator_parts() -> Array:
	return [{"shape": "cyl", "r": 0.012, "h": 0.16, "at": Vector3(0, 0.36, 0), "color": HazoScrap.C_DARK},
		{"shape": "cyl", "r": 0.017, "h": 0.05, "at": Vector3(0, 0.45, 0), "color": HazoScrap.C_DARK},
		{"shape": "box", "size": Vector3(0.1, 0.6, 0.06), "at": Vector3(0.0, -0.01, 0), "color": C_POLY},
		{"shape": "box", "size": Vector3(0.022, 0.42, 0.034), "at": Vector3(-0.085, 0.03, 0), "color": C_POLY * 1.2},
		{"shape": "box", "size": Vector3(0.04, 0.03, 0.03), "at": Vector3(-0.065, 0.22, 0), "color": C_POLY * 1.2},
		{"shape": "box", "size": Vector3(0.04, 0.03, 0.03), "at": Vector3(-0.065, -0.16, 0), "color": C_POLY * 1.2},
		{"shape": "box", "size": Vector3(0.11, 0.04, 0.035), "at": Vector3(0.09, 0.06, 0), "rot": Vector3(0, 0, -15), "color": C_POLY},
		{"shape": "box", "size": Vector3(0.02, 0.15, 0.012), "at": Vector3(0.06, 0.1, 0), "color": C_POLY * 1.3},
		{"shape": "box", "size": Vector3(0.09, 0.028, 0.045), "at": Vector3(0.09, -0.14, 0), "rot": Vector3(0, 0, -10), "color": C_POLY * 0.8},
		{"shape": "box", "size": Vector3(0.07, 0.028, 0.045), "at": Vector3(0.16, -0.155, 0), "rot": Vector3(0, 0, 4), "color": C_POLY * 0.8},
		{"shape": "box", "size": Vector3(0.11, 0.025, 0.065), "at": Vector3(0.0, -0.32, 0), "color": HazoScrap.C_DARK}]

const DESC := {
	&"sulfur": "A yellow crust from the caves. Ground with a hammer it's Sulfur Powder.",
	&"sulfur_powder": "Ground sulfur. With charcoal it makes gunpowder.",
	&"gunpowder": "Black powder. Pellets and shells need it.",
	&"molten_lead": "A Lead Ingot melted in a stove or furnace. Cools back into Lead Nuggets in a few minutes, unless it's kept in a lit fire.",
	&"basic_gun_parts": "A trigger, a hammer and a spring. Every gun needs them.",
	&"l12_magazine": "A long tube magazine for the Zipper. Holds 12 pellets. Hold it and right click to load it.",
	&"crude_pellets": "Small lead balls. Slow, and armour stops them.",
	&"crude_shells": "Pellets packed in a paper case. For the Splitter.",
	&"zipper": "Full-auto pellet pistol. Fed from L12 Magazines: R swaps in your fullest. Long reach, kicks and sways, wears fast.",
	&"sprayer": "Fires two pellets a pull from its C4 cap, which takes four, pushed in one by one.",
	&"splitter_gun": "A break-action double barrel that takes one shell. The shell splits as it fires: brutal up close, useless past it.",
	&"conductor": "A semi-auto rifle in bronze, all brass bands and copper pipes. Heavy, deliberate shots that carry. Fed from I8 Magazines.",
	&"ticker": "A plain iron pistol. Quick, light shots, good up to middling range. Fed from I8 Magazines.",
	&"tagger": "An aluminium sniper rifle with a lens scope. Wild from the hip, a pin through the scope. Its C5 cartridge takes five Assault Rounds, pushed in one by one.",
	&"blaster": "A revolver. R swaps in a fuller S6 Cylinder in a moment, or loads the one in it.",
	&"shredder": "A sawed-off shotgun, up the moment it's in your hand. Two Standard Shells. Point blank, it shreds.",
	&"dictator": "A bullpup rifle with a carry handle. Fires three-round bursts from a B15 Magazine.",
	&"i8_magazine": "A straight magazine for the Conductor and the Ticker. Holds 8 Defense or Assault Rounds, one kind at a time. Hold it and right click to load it.",
	&"s6_cylinder": "The Blaster's cylinder: six chambers. Hold it and right click to load it, and carry a spare.",
	&"b15_magazine": "A curved magazine for the Dictator. Holds 15 Defense or Assault Rounds, one kind at a time.",
	&"standard_shells": "Shotgun shells made with stamped parts. For the Shredder.",
	&"lens": "Ground and polished quartz. A scope needs one.",
}

const RECIPES := [
	{"id": "sulfur_powder", "out": &"sulfur_powder", "n": 2, "in": {&"sulfur": 1},
			"tools": [&"hammer"], "t": 2.0},
	{"id": "gunpowder", "out": &"gunpowder", "n": 2, "in": {&"sulfur_powder": 1, &"charcoal": 1}, "t": 3.0},
	{"id": "crude_pellets", "out": &"crude_pellets", "n": 12, "in": {&"molten_lead": 1, &"gunpowder": 1},
			"tools": [&"hammer"], "station": 2, "t": 4.0},
	{"id": "crude_shells", "out": &"crude_shells", "n": 3,
			"in": {&"gunpowder": 1, &"stone": 1, &"wood": 1, &"molten_lead": 1}, "station": 2, "t": 4.0},
	{"id": "basic_gun_parts", "out": &"basic_gun_parts", "n": 1,
			"in": {&"spring": 1, &"assorted_metals": 1, &"scrap_sheet": 1, &"pipe": 1, &"screws": 2},
			"tools": [&"screwdriver"], "station": 2, "t": 6.0},
	{"id": "l12_magazine", "out": &"l12_magazine", "n": 1,
			"in": {&"pipe": 1, &"spring": 1, &"scrap_sheet": 1, &"screws": 2},
			"tools": [&"screwdriver"], "station": 2, "t": 5.0},
	{"id": "zipper", "out": &"zipper", "n": 1,
			"in": {&"basic_gun_parts": 3, &"scrap_sheet": 4, &"screws": 2, &"assorted_metals": 1},
			"tools": [&"screwdriver", &"hammer"], "station": 2, "t": 12.0},
	{"id": "sprayer", "out": &"sprayer", "n": 1,
			"in": {&"spring": 2, &"basic_gun_parts": 4, &"scrap_sheet": 6, &"screws": 3, &"assorted_metals": 2},
			"tools": [&"screwdriver", &"hammer"], "station": 2, "t": 14.0},
	{"id": "lens", "out": &"lens", "n": 1, "in": {&"quartz_shard": 3},
			"tools": [&"sharpener", &"filer"], "station": 2, "t": 6.0},
	{"id": "i8_magazine", "out": &"i8_magazine", "n": 1,
			"in": {&"ingot:*": 2, &"spring": 1, &"screws": 2},
			"tools": [&"screwdriver"], "station": 2, "t": 5.0},
	{"id": "s6_cylinder", "out": &"s6_cylinder", "n": 1,
			"in": {&"ingot:*": 2, &"stamped_gun_parts:*": 1, &"screws": 1},
			"tools": [&"screwdriver", &"filer"], "station": 3, "t": 6.0},
	{"id": "b15_magazine", "out": &"b15_magazine", "n": 1,
			"in": {&"ingot:*": 3, &"spring": 2, &"screws": 3, &"metal_parts": 1},
			"tools": [&"screwdriver"], "station": 3, "t": 7.0},
	{"id": "standard_shells", "out": &"standard_shells", "n": 4,
			"in": {&"gunpowder": 2, &"metal_parts": 1, &"paper": 1, &"metal_pellets:*": 1},
			"tools": [&"hammer"], "station": 2, "t": 5.0},
	{"id": "conductor", "out": &"conductor", "n": 1,
			"in": {&"ingot:copper5tin1": 10, &"basic_gun_parts": 3, &"scrap_sheet": 4,
				&"assorted_metals": 3, &"screws": 6},
			"tools": [&"screwdriver", &"hammer"], "station": 2, "t": 16.0},
	{"id": "ticker", "out": &"ticker", "n": 1,
			"in": {&"ingot:iron6": 3, &"basic_gun_parts": 2, &"spring": 1, &"screws": 3},
			"tools": [&"screwdriver"], "station": 2, "t": 10.0},
	{"id": "tagger", "out": &"tagger", "n": 1,
			"in": {&"ingot:aluminum6": 6, &"lens": 1, &"basic_gun_parts": 3, &"pipe": 1, &"spring": 1,
				&"screws": 4},
			"tools": [&"screwdriver", &"hammer", &"filer"], "station": 3, "t": 18.0},
	{"id": "blaster", "out": &"blaster", "n": 1,
			"in": {&"stamped_gun_parts:*": 3, &"metal_parts": 2, &"ingot:*": 2, &"spring": 1, &"wood": 1,
				&"screws": 3},
			"tools": [&"screwdriver", &"hammer"], "station": 3, "t": 14.0},
	{"id": "shredder", "out": &"shredder", "n": 1,
			"in": {&"stamped_gun_parts:*": 2, &"pipe": 2, &"metal_parts": 1, &"wood": 1, &"screws": 3},
			"tools": [&"screwdriver", &"hammer"], "station": 3, "t": 12.0},
	{"id": "dictator", "out": &"dictator", "n": 1,
			"in": {&"stamped_gun_parts:*": 4, &"metal_parts": 3, &"scrap_sheet": 4, &"spring": 2,
				&"screws": 6},
			"tools": [&"screwdriver", &"hammer"], "station": 3, "t": 20.0},
	{"id": "splitter_gun", "out": &"splitter_gun", "n": 1,
			"in": {&"pipe": 1, &"basic_gun_parts": 2, &"scrap_ingot": 1, &"screws": 5, &"scrap_sheet": 4, &"blade": 1},
			"tools": [&"screwdriver", &"hammer"], "station": 2, "t": 12.0},
]
