class_name HazoAlloys
extends RefCounted

const K := HazoItems.Kind

const PER_INGOT := 6

const TRAITS := ["hardness", "toughness", "weight", "melting", "conductivity", "rust", "flex"]
const TRAIT_NAMES := {"hardness": "Hardness", "toughness": "Toughness", "weight": "Weight",
	"melting": "Melts at", "conductivity": "Conductivity", "rust": "Rustproof",
	"flex": "Flex"}

const METALS := {
	&"copper": {"name": "Copper", "rarity": 0, "color": Color(0.80, 0.46, 0.26),
		"hardness": 30, "toughness": 60, "weight": 80, "melting": 1085,
		"conductivity": 95, "rust": 60, "flex": 40},
	&"tin": {"name": "Tin", "rarity": 1, "color": Color(0.76, 0.77, 0.75),
		"hardness": 10, "toughness": 20, "weight": 65, "melting": 232,
		"conductivity": 15, "rust": 75, "flex": 20},
	&"zinc": {"name": "Zinc", "rarity": 1, "color": Color(0.62, 0.68, 0.72),
		"hardness": 25, "toughness": 20, "weight": 63, "melting": 420,
		"conductivity": 27, "rust": 50, "flex": 15},
	&"iron": {"name": "Iron", "rarity": 0, "color": Color(0.44, 0.42, 0.41),
		"hardness": 45, "toughness": 70, "weight": 70, "melting": 1538,
		"conductivity": 17, "rust": 10, "flex": 50},
	&"carbon": {"name": "Carbon", "rarity": 0, "color": Color(0.11, 0.11, 0.12),
		"hardness": 80, "toughness": 5, "weight": 20, "melting": 0,
		"conductivity": 10, "rust": 70, "flex": 5},
	&"aluminum": {"name": "Aluminum", "rarity": 2, "color": Color(0.83, 0.85, 0.89),
		"hardness": 25, "toughness": 40, "weight": 25, "melting": 660,
		"conductivity": 60, "rust": 85, "flex": 45},
	&"lead": {"name": "Lead", "rarity": 0, "color": Color(0.34, 0.36, 0.41),
		"hardness": 5, "toughness": 10, "weight": 100, "melting": 327,
		"conductivity": 8, "rust": 90, "flex": 5},
}

const NUGGETS := {
	&"copper_nugget": &"copper", &"tin_nugget": &"tin", &"zinc_nugget": &"zinc",
	&"iron_nugget": &"iron", &"aluminum_nugget": &"aluminum", &"lead_nugget": &"lead",
	&"coal": &"carbon", &"charcoal": &"carbon", &"coke": &"carbon",
	&"graphite": &"carbon",
}

static var world_seed := 0

const STAPLES := {
	"copper5tin1": {"name": "Bronze", "color": Color(0.72, 0.50, 0.24),
		"hardness": 55, "toughness": 65, "weight": 78, "melting": 950,
		"conductivity": 40, "rust": 80, "flex": 45},
	"copper4zinc2": {"name": "Brass", "color": Color(0.84, 0.70, 0.30),
		"hardness": 45, "toughness": 55, "weight": 76, "melting": 920,
		"conductivity": 45, "rust": 70, "flex": 50},
}

const STRAY := 0.35
const RARE_PULL := 0.06

const DEGREES_PER_HEAT := 600.0

static func is_nugget(id: StringName) -> bool:
	return NUGGETS.has(id)

static func metal_of(id: StringName) -> StringName:
	return NUGGETS.get(id, &"")

static func key_of_items(ids: Array) -> String:
	if ids.size() != PER_INGOT:
		return ""
	var counts := {}
	for id in ids:
		var m := metal_of(StringName(id))
		if m == &"":
			return ""
		counts[m] = int(counts.get(m, 0)) + 1
	return key_of(counts)

static func key_of(counts: Dictionary) -> String:
	var out := ""
	for m in METALS:
		var n := int(counts.get(m, 0))
		if n > 0:
			out += str(m) + str(n)
	return out

static func counts_of(key: String) -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("([a-z]+)(\\d+)")
	var total := 0
	for m in re.search_all(key):
		var metal := StringName(m.get_string(1))
		if not METALS.has(metal):
			return {}
		out[metal] = int(m.get_string(2))
		total += int(m.get_string(2))
	return out if total == PER_INGOT else {}

static func is_key(key: String) -> bool:
	return not counts_of(key).is_empty()

static func tier(key: String) -> int:
	var t := 0
	for m in counts_of(key):
		t = maxi(t, int(METALS[m].get("tier", 1)))
	return t

static func pure_metal(key: String) -> StringName:
	var c := counts_of(key)
	return c.keys()[0] if c.size() == 1 else &""

static func is_staple(key: String) -> bool:
	return STAPLES.has(key)

static func common_name(key: String) -> String:
	if STAPLES.has(key):
		return str(STAPLES[key]["name"])
	var m := pure_metal(key)
	return str(METALS[m]["name"]) if m != &"" else ""

static func traits(key: String, seed: int) -> Dictionary:
	var c := counts_of(key)
	if c.is_empty():
		return {}
	if STAPLES.has(key):
		var st := {}
		for t in TRAITS:
			st[t] = float(STAPLES[key][t])
		return st
	var out := {}
	for t in TRAITS:
		out[t] = _blend(c, t)
	if c.size() == 1:
		return out
	var rare := 0.0
	for m in c:
		rare += float(METALS[m]["rarity"]) * float(c[m])
	rare /= float(PER_INGOT)
	for i in TRAITS.size():
		var t: String = TRAITS[i]
		var roll := _roll(seed, key, i) * 2.0 - 1.0
		var f := 1.0 + roll * STRAY + rare * RARE_PULL
		if t == "melting":
			f = 1.0 - roll * STRAY * 0.5 - rare * RARE_PULL - 0.08
			out[t] = roundf(maxf(150.0, float(out[t]) * f))
		elif t == "weight":
			out[t] = clampf(roundf(float(out[t]) * (1.0 + roll * STRAY * 0.6)), 1.0, 100.0)
		else:
			out[t] = clampf(roundf(float(out[t]) * f), 1.0, 100.0)
	return out

static func _blend(c: Dictionary, t: String) -> float:
	var sum := 0.0
	var n := 0
	for m in c:
		if t == "melting" and m == &"carbon":
			continue
		sum += float(METALS[m][t]) * float(c[m])
		n += int(c[m])
	return roundf(sum / float(n)) if n > 0 else 0.0

static func _roll(seed: int, key: String, i: int) -> float:
	var h := hash("%d|%s|%d" % [seed, key, i])
	return float(h & 0xFFFFFF) / float(0xFFFFFF)

static func color(key: String, seed: int) -> Color:
	var c := counts_of(key)
	if c.is_empty():
		return Color(0.6, 0.6, 0.6)
	if STAPLES.has(key):
		return STAPLES[key]["color"]
	var col := Color(0, 0, 0)
	for m in c:
		col += (METALS[m]["color"] as Color) * (float(c[m]) / float(PER_INGOT))
	col.a = 1.0
	if c.size() > 1:
		var hue := _roll(seed, key, 99) * 2.0 - 1.0
		col = col.lerp(Color.from_hsv(fposmod(col.h + hue * 0.08, 1.0), clampf(col.s + 0.1, 0.0, 1.0),
				col.v), 0.35)
	return col

static func melting(key: String, seed: int) -> float:
	var t := traits(key, seed)
	var c := counts_of(key)
	if c.size() == 1 and c.has(&"carbon"):
		return INF
	return float(t.get("melting", INF))

static func heat_needed(key: String, seed: int) -> float:
	return melting(key, seed) / DEGREES_PER_HEAT

static func recipe_text(key: String) -> String:
	var parts := PackedStringArray()
	var c := counts_of(key)
	for m in METALS:
		if c.has(m):
			parts.append("%d %s" % [int(c[m]), METALS[m]["name"]])
	return ", ".join(parts)

static func name_for(key: String, names: Dictionary) -> String:
	var n := common_name(key)
	if n != "":
		return n
	return str(names.get(key, ""))

static func info_lines(key: String, names: Dictionary, seed: int) -> PackedStringArray:
	var out := PackedStringArray()
	var n := name_for(key, names)
	if n == "":
		out.append("Unknown metal.")
	elif pure_metal(key) == &"":
		out.append(recipe_text(key))
	var t := traits(key, seed)
	var bits := PackedStringArray()
	for k in TRAITS:
		if k == "melting":
			var mp := melting(key, seed)
			bits.append("%s %s" % [TRAIT_NAMES[k], "never" if mp == INF else "%d°" % roundi(mp)])
		else:
			bits.append("%s %d" % [TRAIT_NAMES[k], roundi(float(t.get(k, 0.0)))])
	for i in range(0, bits.size(), 2):
		out.append("  ·  ".join(bits.slice(i, i + 2)))
	return out

static func clean_name(raw: String) -> String:
	var s := raw.strip_edges()
	var re := RegEx.create_from_string("[^A-Za-z0-9 '\\-]")
	s = re.sub(s, "", true)
	while s.contains("  "):
		s = s.replace("  ", " ")
	if s.length() < 2 or s.length() > 20:
		return ""
	return s

const C_COAL := Color(0.20, 0.20, 0.22)
const C_CHAR := Color(0.16, 0.14, 0.13)

static func defs() -> Dictionary:
	var out := {}
	for id in NUGGETS:
		var m: StringName = NUGGETS[id]
		if m == &"carbon":
			continue
		var col: Color = METALS[m]["color"]
		out[id] = {"name": "%s Nugget" % METALS[m]["name"], "kind": K.RESOURCE, "stack": 64,
				"size": 0.14, "parts": _lump(col, 0.25 if m == &"aluminum" else 0.12)}
	out[&"coal"] = {"name": "Coal", "kind": K.RESOURCE, "stack": 64, "size": 0.14,
			"parts": [{"shape": "box", "size": Vector3(0.075, 0.06, 0.07), "rot": Vector3(15, 25, 5), "color": C_COAL, "emit": 0.08},
				{"shape": "box", "size": Vector3(0.05, 0.045, 0.05), "at": Vector3(0.045, -0.01, 0.02), "rot": Vector3(-10, 50, 20), "color": C_COAL * 1.5, "emit": 0.08}]}
	out[&"charcoal"] = {"name": "Charcoal", "kind": K.RESOURCE, "stack": 64, "size": 0.16,
			"parts": [{"shape": "cyl", "r": 0.03, "h": 0.12, "rot": Vector3(0, 0, 80), "color": C_CHAR},
				{"shape": "cyl", "r": 0.024, "h": 0.1, "at": Vector3(0, 0.03, 0.03), "rot": Vector3(0, 20, 95), "color": C_CHAR * 1.3}]}
	out[&"ingot"] = {"name": "Ingot", "kind": K.RESOURCE, "stack": 64, "size": 0.16,
			"parts": [{"shape": "box", "size": Vector3(0.16, 0.05, 0.07), "color": Color(0.85, 0.85, 0.85)},
				{"shape": "box", "size": Vector3(0.13, 0.01, 0.05), "at": Vector3(0, 0.028, 0), "color": Color(0.95, 0.95, 0.95)}]}
	var hide := HazoWriting.C_PAPER
	out[&"recipe_note"] = {"name": "Recipe Note", "kind": K.USABLE, "stack": 1, "size": 0.18,
			"parts": [{"shape": "box", "size": Vector3(0.16, 0.006, 0.12), "rot": Vector3(0, 8, 0), "color": hide},
				{"shape": "box", "size": Vector3(0.1, 0.007, 0.006), "at": Vector3(0, 0.002, 0.02), "color": C_CHAR},
				{"shape": "box", "size": Vector3(0.08, 0.007, 0.006), "at": Vector3(-0.01, 0.002, -0.01), "color": C_CHAR}],
			"use": {"primary": {"act": "read", "cd": 0.8}}}
	return out

static func _lump(col: Color, emit: float) -> Array:
	return [{"shape": "box", "size": Vector3(0.07, 0.06, 0.065), "rot": Vector3(12, 22, 4), "color": col, "emit": emit},
		{"shape": "box", "size": Vector3(0.05, 0.045, 0.05), "at": Vector3(0.045, -0.012, 0.02), "rot": Vector3(-8, 48, 14), "color": col * 0.88, "emit": emit},
		{"shape": "box", "size": Vector3(0.038, 0.035, 0.04), "at": Vector3(-0.038, -0.016, 0.028), "rot": Vector3(28, 8, -6), "color": col * 1.08, "emit": emit}]

const DESC := {
	&"copper_nugget": "Copper, as it comes out of the rock. Six of a mix in a crucible make an ingot.",
	&"tin_nugget": "Tin, soft and pale. Melts on a campfire.",
	&"zinc_nugget": "Zinc, brittle and grey-blue. Copper takes it into brass.",
	&"iron_nugget": "Iron, hard and heavy. Wants a very hot fire.",
	&"aluminum_nugget": "Aluminum: rare, light, and it never rusts.",
	&"lead_nugget": "Lead, the heaviest and softest. Melts easily.",
	&"coal": "Carbon from deep in the rock. In a crucible it stands in for a nugget.",
	&"charcoal": "Wood cooked black. It burns hot enough to melt metal, and in a crucible it stands in for a nugget.",
	&"ingot": "A cast bar of metal.",
	&"recipe_note": "An alloy's recipe, written down. Left click with it in hand to read it.",
}

const RECIPES := []
