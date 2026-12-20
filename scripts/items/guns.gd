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
}

const MAGS := {&"l12_magazine": {"cap": 12, "ammo": &"crude_pellets", "per_round": 0.25}}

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

static func _has_mag(s: Dictionary) -> bool:
	return MAGS.has(StringName(str(s.get("f", ""))))

static func ready_to_fire(s: Dictionary) -> bool:
	return not s.is_empty() and is_gun(s["id"]) and not s.has("j") \
			and loaded(s) >= int(gun(s["id"]).get("per_shot", 1))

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

static func _fill_count(inv: HazoInventory, ammo: StringName, n: int, cap: int) -> int:
	return clampi(HazoCrafting.have(inv, ammo), 0, maxi(0, cap - n))

static func reload_time(inv: HazoInventory, s: Dictionary) -> float:
	var g := gun(s.get("id", &""))
	if g.is_empty():
		return 0.0
	var t := 0.0
	if g.has("feeds"):
		if not _swap_from(inv, s, g).is_empty():
			t = float(g["swap"])
	else:
		t = float(g["per_round"]) * _fill_count(inv, g["ammo"], loaded(s), capacity(s))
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
			return changed
		var m: Dictionary = b[0][b[1]]
		var out := {}
		if _has_mag(s):
			out = {"id": StringName(str(s["f"])), "n": 1}
			_set_loaded(out, loaded(s))
		b[0][b[1]] = out
		s["f"] = str(m["id"])
		_set_loaded(s, loaded(m))
		return true
	var want := _fill_count(inv, g["ammo"], loaded(s), capacity(s))
	if want > 0:
		_set_loaded(s, loaded(s) + HazoCrafting.remove(inv, g["ammo"], want))
		changed = true
	return changed

static func load_time(inv: HazoInventory, m: Dictionary) -> float:
	var mag: Dictionary = MAGS.get(m.get("id", &""), {})
	if mag.is_empty():
		return 0.0
	return float(mag["per_round"]) * _fill_count(inv, mag["ammo"], loaded(m), int(mag["cap"]))

static func load_mag(inv: HazoInventory, m: Dictionary) -> bool:
	var mag: Dictionary = MAGS.get(m.get("id", &""), {})
	if mag.is_empty():
		return false
	var want := _fill_count(inv, mag["ammo"], loaded(m), int(mag["cap"]))
	if want <= 0:
		return false
	_set_loaded(m, loaded(m) + HazoCrafting.remove(inv, mag["ammo"], want))
	return true

static func info(s: Dictionary) -> String:
	if is_mag(s["id"]):
		return "Loaded %d / %d." % [loaded(s), capacity(s)]
	var g := gun(s["id"])
	if g.has("feeds") and capacity(s) <= 0:
		return "No magazine."
	var t := "Loaded %d / %d" % [loaded(s), capacity(s)]
	if s.has("j"):
		t += ", jammed"
	return t + "."

static func is_lead_ingot(s: Dictionary) -> bool:
	return not s.is_empty() and s["id"] == &"ingot" and str(s.get("m", "")) == "lead6"

static func cool(slots: Array, dt: float) -> bool:
	var changed := false
	for i in slots.size():
		var s: Dictionary = slots[i]
		if s.is_empty() or s["id"] != &"molten_lead":
			continue
		var h := float(s.get("h", MOLTEN_SECONDS)) - dt
		if h > 0.0:
			s["h"] = h
			continue
		slots[i] = {"id": &"lead_nugget", "n": int(s["n"]) * NUGGETS_PER}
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
	{"id": "splitter_gun", "out": &"splitter_gun", "n": 1,
			"in": {&"pipe": 1, &"basic_gun_parts": 2, &"scrap_ingot": 1, &"screws": 5, &"scrap_sheet": 4, &"blade": 1},
			"tools": [&"screwdriver", &"hammer"], "station": 2, "t": 12.0},
]
