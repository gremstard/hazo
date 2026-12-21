class_name HazoStamping
extends RefCounted

const K := HazoItems.Kind

const ROLES := ["die", "oil", "in", "out", "out"]
const HINTS := {"die": "die", "oil": "oil", "in": "to stamp", "out": "stamped"}
const OIL_PER := 8.0
const DIE_WEAR := 1.0
const PRESS_WEAR := 1.0
const DRY_DIE := 3.0
const DRY_PRESS := 6.0
const PELLETS_PER_POUR := 4

const C_PRESS := Color(0.26, 0.27, 0.29)
const C_DIE := Color(0.50, 0.50, 0.52)
const C_BRASS := Color(0.84, 0.70, 0.30)
const C_MOLTEN := Color(1.0, 0.55, 0.18)

const DIES := {
	&"gun_parts_die": {"name": "Gun Parts Die", "takes": "ingot", "makes": &"stamped_gun_parts", "n": 1},
	&"bullet_core_die": {"name": "Bullet Core Die", "takes": &"molten_pellets", "makes": &"bullet_core", "n": 3},
	&"axe_head_die": {"name": "Axe Head Die", "takes": "ingot", "makes": &"stamped_axe_head", "n": 1},
	&"pickaxe_head_die": {"name": "Pickaxe Head Die", "takes": "ingot", "makes": &"stamped_pickaxe_head", "n": 1},
	&"knife_die": {"name": "Knife Die", "takes": "ingot", "makes": &"stamped_knife_blade", "n": 2},
	&"spearhead_die": {"name": "Spearhead Die", "takes": "ingot", "makes": &"stamped_spearhead", "n": 2},
	&"screwdriver_die": {"name": "Screwdriver Die", "takes": "ingot", "makes": &"screwdriver", "n": 1, "plain": true},
	&"blade_die": {"name": "Blade Die", "takes": "ingot", "makes": &"blade", "n": 1, "plain": true},
	&"gear_die": {"name": "Gear Die", "takes": "ingot", "makes": &"gear", "n": 2, "plain": true},
	&"pipe_die": {"name": "Pipe Die", "takes": "ingot", "makes": &"pipe", "n": 1, "plain": true},
	&"metal_parts_die": {"name": "Metal Parts Die", "takes": "ingot", "makes": &"metal_parts", "n": 2, "plain": true},
}

const MOLTEN := [&"molten_lead", &"molten_metal", &"molten_pellets"]

const OF_METAL := [&"molten_metal", &"molten_pellets", &"metal_pellets", &"bullet_core",
	&"defense_rounds", &"assault_rounds", &"stamped_gun_parts", &"stamped_axe_head",
	&"stamped_pickaxe_head", &"stamped_knife_blade", &"stamped_spearhead"]

static func is_stamper(type: StringName) -> bool:
	return type == &"manual_stamper"

static func is_die(id: StringName) -> bool:
	return DIES.has(id)

static func is_molten(id: StringName) -> bool:
	return MOLTEN.has(id)

static func pair(jacket: String, core: String) -> String:
	return jacket + "/" + core

static func jacket_of(m: String) -> String:
	return m.get_slice("/", 0)

static func core_of(m: String) -> String:
	return m.get_slice("/", 1) if m.contains("/") else m

static func molten_key(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	if s["id"] == &"molten_lead":
		return "lead6"
	return str(s.get("m", ""))

static func tint_key(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	var m := str(s.get("m", ""))
	if s["id"] == &"ingot" or is_die(s["id"]) or (OF_METAL.has(s["id"]) and not is_molten(s["id"])):
		var k := jacket_of(m)
		return k if HazoAlloys.is_key(k) else ""
	return ""

static func fresh() -> Dictionary:
	var slots := []
	for _r in ROLES:
		slots.append({})
	return {"slots": slots, "oil": 0.0, "pulls": 0}

static func pad(p: Dictionary) -> void:
	if not (p.get("slots") is Array):
		p.merge(fresh())
	while (p["slots"] as Array).size() < ROLES.size():
		(p["slots"] as Array).append({})

static func accepts(i: int, id: StringName) -> bool:
	if i < 0 or i >= ROLES.size():
		return false
	match str(ROLES[i]):
		"die":
			return is_die(id)
		"oil":
			return id == &"crude_oil" or id == &"whale_oil"
		"in":
			return id == &"ingot" or id == &"scrap_ingot" or id == &"molten_pellets"
	return false

static func hints() -> Array:
	var out := []
	for r in ROLES:
		out.append(HINTS.get(r, ""))
	return out

static func ghosts() -> Array:
	return [&"gun_parts_die", &"crude_oil", &"", &"", &""]

static func _metal_in(s: Dictionary) -> String:
	if s["id"] == &"scrap_ingot":
		return "scrap"
	return str(s.get("m", ""))

static func stampable(key: String) -> bool:
	if key == "scrap":
		return true
	if key.contains("/"):
		return stampable(jacket_of(key)) and stampable(core_of(key))
	return HazoAlloys.is_key(key) and HazoAlloys.tier(key) <= 1

static func would_make(p: Dictionary) -> Dictionary:
	var slots: Array = p.get("slots", [])
	if slots.size() < ROLES.size():
		return {}
	var die: Dictionary = slots[0]
	var s: Dictionary = slots[2]
	if die.is_empty() or s.is_empty() or not is_die(die["id"]):
		return {}
	var d: Dictionary = DIES[die["id"]]
	var takes = d["takes"]
	if typeof(takes) == TYPE_STRING and str(takes) == "ingot":
		if s["id"] != &"ingot" and s["id"] != &"scrap_ingot":
			return {}
	elif s["id"] != takes:
		return {}
	var m := _metal_in(s)
	if not stampable(m):
		return {}
	var out := {"id": d["makes"], "n": int(d["n"]), "m": "" if bool(d.get("plain", false)) else m}
	return out if _room(slots, out) else {}

static func _room(slots: Array, out: Dictionary) -> bool:
	var room := 0
	for i in ROLES.size():
		if ROLES[i] != "out":
			continue
		var s: Dictionary = slots[i]
		if s.is_empty():
			room += HazoItems.max_stack(out["id"])
		elif s["id"] == out["id"] and str(s.get("m", "")) == str(out["m"]):
			room += HazoItems.max_stack(out["id"]) - int(s["n"])
	return room >= int(out["n"])

static func pull(p: Dictionary, die_max: float) -> String:
	var out := would_make(p)
	if out.is_empty():
		return ""
	var slots: Array = p["slots"]
	if float(p.get("oil", 0.0)) < 1.0 and not slots[1].is_empty():
		var o: Dictionary = slots[1]
		o["n"] = int(o["n"]) - 1
		if int(o["n"]) <= 0:
			slots[1] = {}
		p["oil"] = float(p.get("oil", 0.0)) + OIL_PER
	var dry := float(p.get("oil", 0.0)) < 1.0
	if not dry:
		p["oil"] = float(p["oil"]) - 1.0
	var s: Dictionary = slots[2]
	s["n"] = int(s["n"]) - 1
	if int(s["n"]) <= 0:
		slots[2] = {}
	_put(slots, out)
	var die: Dictionary = slots[0]
	die["d"] = float(die.get("d", die_max)) - (DRY_DIE if dry else DIE_WEAR)
	if float(die["d"]) <= 0.0:
		slots[0] = {}
		p["die_broke"] = true
	p["pulls"] = int(p.get("pulls", 0)) + 1
	return "dry" if dry else "stamped"

static func press_wear(result: String) -> float:
	return DRY_PRESS if result == "dry" else PRESS_WEAR

static func _put(slots: Array, out: Dictionary) -> void:
	var n := int(out["n"])
	for want_empty in [false, true]:
		for i in ROLES.size():
			if n <= 0 or ROLES[i] != "out":
				continue
			var s: Dictionary = slots[i]
			if not want_empty and not s.is_empty() and s["id"] == out["id"] \
					and str(s.get("m", "")) == str(out["m"]):
				var add := mini(n, HazoItems.max_stack(out["id"]) - int(s["n"]))
				s["n"] = int(s["n"]) + add
				n -= add
			elif want_empty and s.is_empty():
				slots[i] = {"id": out["id"], "n": n}
				if str(out["m"]) != "":
					slots[i]["m"] = str(out["m"])
				n = 0

static func cooks_into(s: Dictionary, rate: float, seed: int) -> Dictionary:
	if s.is_empty():
		return {}
	var key := ""
	var made := &""
	if s["id"] == &"ingot":
		key = str(s.get("m", ""))
		made = &"molten_lead" if key == "lead6" else &"molten_metal"
	elif s["id"] == &"metal_pellets":
		key = jacket_of(str(s.get("m", "")))
		made = &"molten_pellets"
	else:
		return {}
	if not HazoAlloys.is_key(key):
		return {}
	if key != "lead6" and rate * HazoAlloys.DEGREES_PER_HEAT < HazoAlloys.melting(key, seed):
		return {}
	if made == &"molten_lead":
		return {"id": made, "m": ""}
	return {"id": made, "m": str(s.get("m", ""))}

static func cooled(s: Dictionary) -> Dictionary:
	match s["id"]:
		&"molten_lead":
			return {"id": &"lead_nugget", "n": int(s["n"]) * HazoGuns.NUGGETS_PER}
		&"molten_metal":
			var key := str(s.get("m", ""))
			var pure := HazoAlloys.pure_metal(key)
			if pure != &"" and pure != &"carbon":
				return {"id": StringName(str(pure) + "_nugget"), "n": int(s["n"]) * HazoAlloys.PER_INGOT}
			return {"id": &"ingot", "n": int(s["n"]), "m": key}
		&"molten_pellets":
			return {"id": &"metal_pellets", "n": int(s["n"]), "m": str(s.get("m", ""))}
	return s

static func pour(core: Dictionary, jacket: Dictionary) -> Dictionary:
	if core.is_empty() or jacket.is_empty() or not core["id"] in [&"molten_lead", &"molten_metal"] \
			or not jacket["id"] in [&"molten_lead", &"molten_metal"]:
		return {}
	var ck := molten_key(core)
	var jk := molten_key(jacket)
	if not HazoAlloys.is_key(ck) or not HazoAlloys.is_key(jk):
		return {}
	var h := minf(float(core.get("h", HazoGuns.MOLTEN_SECONDS)), float(jacket.get("h", HazoGuns.MOLTEN_SECONDS)))
	return {"id": &"molten_pellets", "n": PELLETS_PER_POUR, "m": pair(jk, ck), "h": h}

static func round_stats(id: StringName, m: String, seed: int) -> Dictionary:
	var j := HazoAlloys.traits(jacket_of(m), seed)
	var c := HazoAlloys.traits(core_of(m), seed)
	if j.is_empty() or c.is_empty():
		return {}
	var big := id == &"assault_rounds"
	var dmg := (0.5 + 0.5 * float(c["weight"]) / 100.0) * (1.5 if big else 1.0)
	var pierce := clampf(float(j["hardness"]) / 100.0 + (0.15 if big else 0.0), 0.0, 0.9)
	var speed := 1.2 - 0.4 * (float(j["weight"]) + float(c["weight"])) / 200.0
	return {"dmg": dmg, "pierce": pierce, "speed": speed}

static func defs() -> Dictionary:
	var out := {
		&"lever": {"name": "Lever", "kind": K.RESOURCE, "stack": 16, "size": 0.45,
			"parts": [{"shape": "cyl", "r": 0.016, "h": 0.42, "rot": Vector3(0, 0, 20), "color": HazoScrap.C_SCRAP},
				{"shape": "ball", "r": 0.03, "at": Vector3(-0.07, 0.2, 0), "color": HazoScrap.C_GRIP},
				{"shape": "cyl", "r": 0.03, "h": 0.06, "at": Vector3(0.07, -0.2, 0), "rot": Vector3(90, 0, 0), "color": HazoScrap.C_CAST}]},
		&"piston": {"name": "Piston", "kind": K.RESOURCE, "stack": 16, "size": 0.3,
			"parts": [{"shape": "cyl", "r": 0.045, "h": 0.2, "color": HazoScrap.C_SCRAP},
				{"shape": "cyl", "r": 0.018, "h": 0.14, "at": Vector3(0, 0.16, 0), "color": HazoScrap.C_STEEL},
				{"shape": "ring", "r": 0.046, "t": 0.008, "at": Vector3(0, 0.06, 0), "color": HazoScrap.C_DARK}]},
		&"manual_stamper": {"name": "Manual Stamper", "kind": K.PLACEABLE, "stack": 1, "size": 0.8,
			"parts": frame_parts() + ram_parts(0.0) + lever_parts(), "use": HazoItems._PLACE},
		&"molten_metal": {"name": "Molten Metal", "kind": K.RESOURCE, "stack": 8, "size": 0.16,
			"parts": [{"shape": "cyl", "r": 0.06, "h": 0.05, "color": HazoItems.C_STONE * 0.8},
				{"shape": "cyl", "r": 0.05, "h": 0.01, "at": Vector3(0, 0.025, 0), "color": C_MOLTEN, "emit": 0.9}]},
		&"molten_pellets": {"name": "Molten Pellets", "kind": K.RESOURCE, "stack": 32, "size": 0.12,
			"parts": _balls(C_MOLTEN, 0.9)},
		&"metal_pellets": {"name": "Pellets", "kind": K.RESOURCE, "stack": 32, "size": 0.12,
			"parts": _balls(HazoScrap.C_COPPER, 0.0)},
		&"bullet_core": {"name": "Bullet Core", "kind": K.RESOURCE, "stack": 96, "size": 0.08,
			"parts": [{"shape": "cyl", "r": 0.008, "h": 0.022, "color": HazoScrap.C_COPPER},
				{"shape": "blade", "r": 0.008, "h": 0.012, "at": Vector3(0, 0.017, 0), "color": HazoScrap.C_COPPER * 1.1}]},
		&"defense_rounds": {"name": "Defense Rounds", "kind": K.RESOURCE, "stack": 96, "size": 0.09,
			"parts": _round(0.009, 0.03)},
		&"assault_rounds": {"name": "Assault Rounds", "kind": K.RESOURCE, "stack": 96, "size": 0.11,
			"parts": _round(0.011, 0.045)},
		&"stamped_gun_parts": {"name": "Stamped Gun Parts", "kind": K.RESOURCE, "stack": 16, "size": 0.24,
			"parts": [{"shape": "cyl", "r": 0.014, "h": 0.2, "rot": Vector3(0, 0, 90), "color": C_DIE},
				{"shape": "box", "size": Vector3(0.08, 0.05, 0.03), "at": Vector3(0.02, -0.03, 0), "color": C_DIE * 0.85},
				{"shape": "ring", "r": 0.02, "t": 0.006, "at": Vector3(-0.06, -0.03, 0), "color": C_DIE * 1.1}]},
		&"stamped_axe_head": {"name": "Stamped Axe Head", "kind": K.RESOURCE, "stack": 16, "size": 0.2,
			"parts": [{"shape": "blade", "r": 0.08, "h": 0.18, "rot": Vector3(0, 0, -90), "color": C_DIE},
				{"shape": "box", "size": Vector3(0.06, 0.06, 0.05), "at": Vector3(-0.1, 0, 0), "color": C_DIE * 0.9}]},
		&"stamped_pickaxe_head": {"name": "Stamped Pickaxe Head", "kind": K.RESOURCE, "stack": 16, "size": 0.3,
			"parts": [{"shape": "blade", "r": 0.04, "h": 0.18, "at": Vector3(0.1, 0, 0), "rot": Vector3(0, 0, -95), "color": C_DIE},
				{"shape": "blade", "r": 0.035, "h": 0.15, "at": Vector3(-0.09, 0, 0), "rot": Vector3(0, 0, 95), "color": C_DIE * 0.9}]},
		&"stamped_knife_blade": {"name": "Stamped Knife Blade", "kind": K.RESOURCE, "stack": 16, "size": 0.16,
			"parts": [{"shape": "blade", "r": 0.024, "h": 0.15, "color": C_DIE}]},
		&"stamped_spearhead": {"name": "Stamped Spearhead", "kind": K.RESOURCE, "stack": 16, "size": 0.2,
			"parts": [{"shape": "blade", "r": 0.04, "h": 0.2, "color": C_DIE},
				{"shape": "cyl", "r": 0.018, "h": 0.05, "at": Vector3(0, -0.12, 0), "color": C_DIE * 0.85}]},
		&"metal_parts": {"name": "Metal Parts", "kind": K.RESOURCE, "stack": 64, "size": 0.16,
			"parts": [{"shape": "box", "size": Vector3(0.09, 0.02, 0.05), "color": C_DIE * 1.15},
				{"shape": "cyl", "r": 0.012, "h": 0.07, "at": Vector3(0.0, 0.02, 0.0), "rot": Vector3(0, 0, 90), "color": C_DIE * 0.9},
				{"shape": "ring", "r": 0.018, "t": 0.006, "at": Vector3(0.03, 0.015, 0.02), "color": C_BRASS},
				{"shape": "box", "size": Vector3(0.025, 0.03, 0.025), "at": Vector3(-0.03, 0.02, -0.01), "color": C_DIE}]},
	}
	for id in DIES:
		out[id] = {"name": DIES[id]["name"], "kind": K.TOOL, "stack": 1, "size": 0.16, "dur": 60.0,
			"parts": [{"shape": "box", "size": Vector3(0.14, 0.06, 0.14), "color": C_DIE},
				{"shape": "box", "size": Vector3(0.08, 0.008, 0.05), "at": Vector3(0, 0.032, 0), "color": C_DIE * 0.6}]}
	return out

static func _balls(col: Color, emit: float) -> Array:
	return [{"shape": "ball", "r": 0.014, "color": col, "emit": emit},
		{"shape": "ball", "r": 0.014, "at": Vector3(0.026, -0.004, 0.008), "color": col * 0.9, "emit": emit},
		{"shape": "ball", "r": 0.014, "at": Vector3(0.01, -0.004, 0.026), "color": col * 1.1, "emit": emit},
		{"shape": "ball", "r": 0.013, "at": Vector3(-0.018, -0.005, 0.012), "color": col * 0.95, "emit": emit}]

static func _round(r: float, h: float) -> Array:
	return [{"shape": "cyl", "r": r, "h": h, "color": C_BRASS},
		{"shape": "blade", "r": r * 0.95, "h": h * 0.55, "at": Vector3(0, h * 0.75, 0), "color": HazoScrap.C_COPPER},
		{"shape": "cyl", "r": r * 1.08, "h": h * 0.08, "at": Vector3(0, -h * 0.5, 0), "color": C_BRASS * 0.85}]

static func frame_parts() -> Array:
	var press := C_PRESS
	return [{"shape": "box", "size": Vector3(0.9, 0.6, 0.6), "at": Vector3(0, -0.4, 0), "color": press * 0.8},
		{"shape": "box", "size": Vector3(1.0, 0.08, 0.7), "at": Vector3(0, -0.06, 0), "color": HazoItems.C_WOOD},
		{"shape": "box", "size": Vector3(0.3, 0.08, 0.3), "at": Vector3(0, 0.02, 0), "color": C_DIE},
		{"shape": "cyl", "r": 0.04, "h": 0.66, "at": Vector3(-0.3, 0.31, 0), "color": press},
		{"shape": "cyl", "r": 0.04, "h": 0.66, "at": Vector3(0.3, 0.31, 0), "color": press},
		{"shape": "box", "size": Vector3(0.76, 0.1, 0.16), "at": Vector3(0, 0.63, 0), "color": press},
		{"shape": "cyl", "r": 0.05, "h": 0.22, "at": Vector3(-0.12, 0.49, 0), "color": HazoScrap.C_SCRAP},
		{"shape": "cyl", "r": 0.05, "h": 0.22, "at": Vector3(0.12, 0.49, 0), "color": HazoScrap.C_SCRAP},
		{"shape": "ring", "r": 0.09, "t": 0.02, "at": Vector3(0.34, 0.5, 0.0), "rot": Vector3(0, 0, 90), "color": HazoScrap.C_RUST},
		{"shape": "ring", "r": 0.06, "t": 0.016, "at": Vector3(0.36, 0.36, 0.0), "rot": Vector3(0, 0, 90), "color": HazoScrap.C_RUST * 1.1}]

static func ram_parts(down: float) -> Array:
	return [{"shape": "cyl", "r": 0.022, "h": 0.22, "at": Vector3(0, 0.33 - down, 0), "color": HazoScrap.C_STEEL},
		{"shape": "box", "size": Vector3(0.24, 0.1, 0.24), "at": Vector3(0, 0.18 - down, 0), "color": C_PRESS * 1.2}]

const LEVER_PIVOT := Vector3(0.43, 0.42, 0)

static func lever_parts() -> Array:
	return [{"shape": "cyl", "r": 0.016, "h": 0.42, "at": LEVER_PIVOT + Vector3(0, 0.2, 0), "color": HazoScrap.C_SCRAP},
		{"shape": "ball", "r": 0.032, "at": LEVER_PIVOT + Vector3(0, 0.42, 0), "color": HazoScrap.C_GRIP}]

static func dress(body: Node3D, p: Dictionary) -> void:
	var ram := body.get_node_or_null(^"Ram") as MeshInstance3D
	var lever := body.get_node_or_null(^"Lever") as Node3D
	if ram == null:
		ram = MeshInstance3D.new()
		ram.name = "Ram"
		ram.mesh = HazoItemModels.build(ram_parts(0.0))
		body.add_child(ram)
		lever = Node3D.new()
		lever.name = "Lever"
		lever.position = LEVER_PIVOT
		var lm := MeshInstance3D.new()
		var parts := []
		for part in lever_parts():
			var q: Dictionary = part.duplicate()
			q["at"] = (q["at"] as Vector3) - LEVER_PIVOT
			parts.append(q)
		lm.mesh = HazoItemModels.build(parts)
		lever.add_child(lm)
		body.add_child(lever)
		body.set_meta(&"pulls", int(p.get("pulls", 0)))
		return
	var pulls := int(p.get("pulls", 0))
	if pulls == int(body.get_meta(&"pulls", pulls)):
		return
	body.set_meta(&"pulls", pulls)
	if not body.is_inside_tree():
		return
	var t := body.create_tween()
	t.tween_property(lever, "rotation:z", deg_to_rad(-75.0), 0.12)
	t.parallel().tween_property(ram, "position:y", -0.11, 0.1).set_delay(0.05)
	t.tween_property(ram, "position:y", 0.0, 0.35)
	t.parallel().tween_property(lever, "rotation:z", 0.0, 0.45)

const DESC := {
	&"lever": "A long pipe handle on a pivot.",
	&"piston": "A pipe in a pipe, oiled. Pushes hard.",
	&"manual_stamper": "Put a die and something to stamp in it, pull the lever. Keep it oiled. Only stamps soft metals.",
	&"molten_metal": "An ingot melted in a stove or furnace. Pour another molten metal into it for pellets. Cools in a few minutes.",
	&"molten_pellets": "A molten core in a molten jacket. Stamp them into bullet cores before they cool.",
	&"metal_pellets": "Pellets gone cold. A stove or furnace melts them again.",
	&"bullet_core": "A stamped bullet. With brass and gunpowder it's a round.",
	&"defense_rounds": "Brass rounds for the next guns. What they're made of decides how they hit.",
	&"assault_rounds": "Bigger brass rounds, made with more care. Hit harder, pierce more.",
	&"stamped_gun_parts": "Precise parts stamped from metal: barrels, bolts, slides.",
	&"stamped_axe_head": "An axe head. With a shaft and string, an axe.",
	&"stamped_pickaxe_head": "A pickaxe head. With a shaft and string, a pickaxe.",
	&"stamped_knife_blade": "A knife blade. With a stick and string, a knife.",
	&"stamped_spearhead": "A spearhead. With a pole and string, a spear.",
	&"gun_parts_die": "A stamper's die for gun parts. Wears with every stamp.",
	&"bullet_core_die": "A stamper's die for bullet cores, from molten pellets.",
	&"axe_head_die": "A stamper's die for axe heads.",
	&"pickaxe_head_die": "A stamper's die for pickaxe heads.",
	&"knife_die": "A stamper's die for knife blades, two at a time.",
	&"spearhead_die": "A stamper's die for spearheads, two at a time.",
	&"screwdriver_die": "A stamper's die for screwdrivers.",
	&"blade_die": "A stamper's die for blades, like the ones found in crates.",
	&"gear_die": "A stamper's die for gears, two at a time.",
	&"pipe_die": "A stamper's die for pipes.",
	&"metal_parts_die": "A stamper's die for Metal Parts, two at a time.",
	&"metal_parts": "Small, precise stamped parts. Better than Assorted Metals: the stamped guns and their shells need them.",
}

const _IRON_OR_BRONZE := &"ingot:iron6,copper5tin1"
static var RECIPES: Array = _recipes()

static func _recipes() -> Array:
	var out := [
		{"id": "lever", "out": &"lever", "n": 1, "in": {&"pipe": 3, &"screws": 2},
				"tools": [&"screwdriver"], "station": 2, "t": 5.0},
		{"id": "piston", "out": &"piston", "n": 1, "in": {&"pipe": 2, &"oil": 1, &"assorted_metals": 1},
				"tools": [&"hammer"], "station": 2, "t": 6.0},
		{"id": "manual_stamper", "out": &"manual_stamper", "n": 1,
				"in": {&"lever": 1, &"gear": 2, &"piston": 2, &"water": 1, &"pipe": 2, &"oil": 1,
					&"ingot:iron6": 8, &"ingot:copper5tin1": 4, &"table": 1, &"scrap_sheet": 4},
				"tools": [&"hammer", &"screwdriver"], "station": 2, "t": 20.0},
		{"id": "defense_rounds", "out": &"defense_rounds", "n": 4,
				"in": {&"bullet_core:*": 4, &"ingot:copper4zinc2": 1, &"gunpowder": 2},
				"tools": [&"hammer"], "station": 2, "t": 6.0, "metal_out": &"bullet_core:*"},
		{"id": "assault_rounds", "out": &"assault_rounds", "n": 3,
				"in": {&"bullet_core:*": 6, &"ingot:copper4zinc2": 2, &"gunpowder": 4},
				"tools": [&"hammer", &"screwdriver"], "station": 3, "t": 9.0, "metal_out": &"bullet_core:*"},
	]
	for id in DIES:
		out.append({"id": str(id), "out": id, "n": 1, "in": {_IRON_OR_BRONZE: 2},
				"tools": [&"hammer", &"filer"], "station": 2, "t": 8.0, "metal_out": _IRON_OR_BRONZE})
	return out
