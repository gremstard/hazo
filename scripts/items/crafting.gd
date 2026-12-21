class_name HazoCrafting
extends RefCounted

const STATION_REACH := 3.5

const STATION_NAMES := ["", "Crude Workstation", "Scrap Workbench", "Cast Workbench"]

const TOOL_ALIASES := {
	&"hammer": [&"hammer", &"cast_hammer"],
	&"sharpener": [&"sharpener", &"scrap_sharpener"],
}

static var RECIPES: Array = _screwdrivers(_NATURAL + HazoScrap.RECIPES + HazoElectrics.RECIPES \
		+ HazoStorage.RECIPES + HazoAlloys.RECIPES + HazoGuns.RECIPES + HazoWriting.RECIPES \
		+ HazoStamping.RECIPES + HazoCast.RECIPES)

static func _screwdrivers(list: Array) -> Array:
	var out := []
	for r in list:
		if (r["in"] as Dictionary).has(&"screws") and not Array(r.get("tools", [])).has(&"screwdriver"):
			r = (r as Dictionary).duplicate()
			r["tools"] = Array(r.get("tools", [])) + [&"screwdriver"]
		out.append(r)
	return out

const _NATURAL := [
	{"id": "string", "out": &"string", "n": 1, "in": {&"fiber": 3}, "t": 1.5},
	{"id": "weave_patch", "out": &"weave_patch", "n": 1, "in": {&"fiber": 4}, "t": 2.0},
	{"id": "large_weave", "out": &"large_weave", "n": 1, "in": {&"weave_patch": 12}, "t": 5.0},
	{"id": "stick_twigs", "out": &"stick", "n": 1, "in": {&"twig": 4}, "t": 1.0},
	{"id": "stick_branch", "out": &"stick", "n": 1, "in": {&"branch": 1}, "t": 1.0},
	{"id": "stick_wood", "out": &"stick", "n": 1, "in": {&"wood": 2}, "t": 1.0},
	{"id": "shaft_branch", "out": &"shaft", "n": 1, "in": {&"branch": 3}, "t": 2.0},
	{"id": "shaft_sticks", "out": &"shaft", "n": 1, "in": {&"stick": 8}, "t": 2.0},
	{"id": "shaft_wood", "out": &"shaft", "n": 1, "in": {&"wood": 5}, "t": 2.0},
	{"id": "pole_wood", "out": &"pole", "n": 1, "in": {&"wood": 8}, "t": 3.0},
	{"id": "cobble_stone", "out": &"cobble", "n": 5, "in": {&"stone": 1}, "t": 1.5},
	{"id": "stone_cobble", "out": &"stone", "n": 1, "in": {&"cobble": 7}, "t": 1.5},
	{"id": "hammer", "out": &"hammer", "n": 1, "in": {&"shaft": 1, &"wood": 10}, "t": 4.0},
	{"id": "crude_workstation", "out": &"crude_workstation", "n": 1,
			"in": {&"stone": 20, &"string": 4, &"pole": 2}, "t": 8.0},
	{"id": "knife", "out": &"knife", "n": 1,
			"in": {&"sharpened_pebble": 1, &"string": 2, &"stick": 1}, "t": 3.0},
	{"id": "large_hammer", "out": &"large_hammer", "n": 1,
			"in": {&"shaft": 1, &"string": 2, &"flattened_cobble": 1}, "t": 5.0},
	{"id": "crude_pick", "out": &"crude_pick", "n": 1,
			"in": {&"shaft": 1, &"string": 2, &"sharpened_cobble": 1}, "t": 5.0},
	{"id": "doublehammer", "out": &"doublehammer", "n": 1,
			"in": {&"shaft": 1, &"string": 3, &"flattened_cobble": 2}, "t": 6.0},
	{"id": "cutter_axe", "out": &"cutter_axe", "n": 1,
			"in": {&"shaft": 1, &"string": 3, &"sharpened_cobble": 2}, "t": 6.0},
	{"id": "crude_axe", "out": &"crude_axe", "n": 1,
			"in": {&"shaft": 1, &"string": 3, &"sharpened_cobble": 1, &"flattened_cobble": 1}, "t": 6.0},
	{"id": "crude_pike", "out": &"crude_pike", "n": 1,
			"in": {&"pole": 1, &"string": 2, &"sharpened_pebble": 1}, "t": 5.0},
	{"id": "crude_dart", "out": &"crude_dart", "n": 1,
			"in": {&"shaft": 1, &"string": 2, &"sharpened_pebble": 1}, "t": 4.0},
	{"id": "mini_pick", "out": &"mini_pick", "n": 1,
			"in": {&"stick": 1, &"string": 1, &"sharpened_pebble": 1}, "t": 4.0},
	{"id": "pole_branch", "out": &"pole", "n": 1, "in": {&"branch": 2},
			"tools": [&"hammer"], "station": true, "t": 3.0},
	{"id": "cobble_pebble", "out": &"cobble", "n": 1, "in": {&"pebble": 3},
			"tools": [&"hammer"], "station": true, "t": 2.0},
	{"id": "sharpened_cobble", "out": &"sharpened_cobble", "n": 1, "in": {&"cobble": 1},
			"tools": [&"sharpener"], "station": true, "t": 3.0},
	{"id": "sharpened_pebble", "out": &"sharpened_pebble", "n": 1, "in": {&"pebble": 1},
			"tools": [&"sharpener"], "station": true, "t": 2.5},
	{"id": "sharpener", "out": &"sharpener", "n": 1, "in": {&"quartz_shard": 2},
			"tools": [&"hammer", &"rock"], "station": true, "t": 4.0},
	{"id": "flattened_cobble", "out": &"flattened_cobble", "n": 1, "in": {&"cobble": 1},
			"tools": [&"hammer", &"sharpener"], "station": true, "t": 3.0},
	{"id": "fiber_wall", "out": &"fiber_wall", "n": 1, "in": {&"pole": 4, &"large_weave": 2}, "t": 6.0},
	{"id": "fiber_foundation", "out": &"fiber_foundation", "n": 1,
			"in": {&"pole": 8, &"shaft": 8, &"string": 10, &"large_weave": 1}, "t": 10.0},
	{"id": "fiber_ceiling", "out": &"fiber_ceiling", "n": 1,
			"in": {&"pole": 4, &"shaft": 6, &"string": 5, &"large_weave": 2}, "t": 8.0},
	{"id": "fiber_door", "out": &"fiber_door", "n": 1,
			"in": {&"pole": 1, &"shaft": 4, &"string": 6, &"large_weave": 2}, "t": 8.0},
	{"id": "wooden_wall", "out": &"wooden_wall", "n": 1,
			"in": {&"pole": 8, &"string": 4, &"wood": 16}, "t": 8.0},
	{"id": "wooden_foundation", "out": &"wooden_foundation", "n": 1,
			"in": {&"pole": 12, &"string": 6, &"wood": 22}, "t": 12.0},
	{"id": "wooden_ceiling", "out": &"wooden_ceiling", "n": 1,
			"in": {&"pole": 4, &"wood": 12, &"large_weave": 2}, "t": 9.0},
	{"id": "wooden_door", "out": &"wooden_door", "n": 1,
			"in": {&"wood": 18, &"pole": 2, &"string": 4}, "t": 9.0},
	{"id": "fiber_sleeping_bag", "out": &"fiber_sleeping_bag", "n": 1,
			"in": {&"string": 5, &"large_weave": 1}, "t": 6.0},
	{"id": "pitcher", "out": &"pitcher", "n": 1, "in": {&"large_weave": 1, &"string": 2}, "t": 4.0},
	{"id": "sack", "out": &"sack", "n": 1, "in": {&"large_weave": 3, &"string": 2}, "t": 5.0},
	{"id": "fiber_beanie", "out": &"fiber_beanie", "n": 1,
			"in": {&"large_weave": 1, &"string": 1}, "t": 4.0},
	{"id": "fiber_pack", "out": &"fiber_pack", "n": 1,
			"in": {&"string": 12, &"large_weave": 2, &"wood": 2}, "station": true, "t": 8.0},
	{"id": "fiber_dress", "out": &"fiber_dress", "n": 1,
			"in": {&"large_weave": 3, &"weave_patch": 4, &"string": 8},
			"tools": [&"hammer"], "station": true, "t": 8.0},
	{"id": "fiber_belt", "out": &"fiber_belt", "n": 1,
			"in": {&"fiber": 4, &"string": 6}, "station": true, "t": 5.0},
	{"id": "wood_chestplate", "out": &"wood_chestplate", "n": 1,
			"in": {&"wood": 8, &"string": 4}, "tools": [&"hammer"], "station": true, "t": 7.0},
	{"id": "crude_hoe", "out": &"crude_hoe", "n": 1,
			"in": {&"sharpened_pebble": 3, &"string": 6, &"shaft": 1}, "t": 5.0},
	{"id": "flint_and_pyrite", "out": &"flint_and_pyrite", "n": 1,
			"in": {&"pyrite_nugget": 1, &"flint": 1}, "t": 2.0},
	{"id": "adobe", "out": &"adobe", "n": 1, "in": {&"dirt": 8, &"water": 1},
			"station": true, "t": 5.0},
	{"id": "clay", "out": &"clay", "n": 1, "in": {&"dirt": 5, &"water": 1},
			"station": true, "t": 4.0},
	{"id": "bowl", "out": &"bowl", "n": 1, "in": {&"clay": 6}, "station": true, "t": 5.0},
	{"id": "cup", "out": &"cup", "n": 1, "in": {&"clay": 4}, "station": true, "t": 4.0},
	{"id": "bowl_of_berries", "out": &"bowl_of_berries", "n": 1,
			"in": {&"bowl": 1, &"berries": 8}, "t": 2.0},
	{"id": "cup_of_water", "out": &"cup_of_water", "n": 1,
			"in": {&"cup": 1, &"fresh_water": 1}, "t": 1.5},
	{"id": "berry_juice_cup", "out": &"berry_juice", "n": 1,
			"in": {&"cup": 1, &"berries": 6, &"fresh_water": 1}, "t": 2.5},
	{"id": "berry_juice_water", "out": &"berry_juice", "n": 1,
			"in": {&"cup_of_water": 1, &"berries": 6}, "t": 2.0},
]

static func all_tools() -> Array[StringName]:
	var out: Array[StringName] = []
	for r in RECIPES:
		for t in r.get("tools", []):
			for a in TOOL_ALIASES.get(t, [t]):
				if not out.has(a):
					out.append(a)
	return out

static func has_tool(inv: HazoInventory, t: StringName) -> bool:
	for a in TOOL_ALIASES.get(t, [t]):
		if inv.count_of(a) > 0:
			return true
	return false

static func needs_tier(r: Dictionary) -> int:
	return int(r.get("station", 0))

static func seconds(r: Dictionary, times: int, speed: float = 1.0) -> float:
	if dev_instant:
		return 0.05
	return float(r.get("t", 1.0)) * maxi(1, times) / maxf(speed, 0.01)

static var dev_instant := false

static func listed(inv: HazoInventory, r: Dictionary, tier = 0) -> bool:
	if needs_tier(r) > int(tier):
		return false
	for id in r["in"]:
		if have(inv, id) > 0:
			return true
	return false

static func recipe(id: String) -> Dictionary:
	for r in RECIPES:
		if r["id"] == id:
			return r
	return {}

static func in_bench(bench: Array, t: StringName) -> bool:
	for s in bench:
		if not s.is_empty() and (TOOL_ALIASES.get(t, [t]) as Array).has(s["id"]):
			return true
	return false

static func missing(inv: HazoInventory, r: Dictionary, tier = 0, times: int = 1,
		bench: Variant = null) -> Dictionary:
	var out := {}
	var short := {}
	for id in r["in"]:
		var need := int(r["in"][id]) * times
		var got := have(inv, id)
		if got < need:
			short[id] = need - got
	if not short.is_empty():
		out["items"] = short
	var tools := []
	for t in r.get("tools", []):
		var ok := has_tool(inv, t)
		if bench is Array:
			ok = in_bench(bench, t) or (needs_tier(r) == 0 and ok)
		if not ok:
			tools.append(t)
	if not tools.is_empty():
		out["tools"] = tools
	if needs_tier(r) > int(tier):
		out["station"] = needs_tier(r)
	return out

static func how_many(inv: HazoInventory, r: Dictionary, cap: int = 99) -> int:
	var n := cap
	for id in r["in"]:
		n = mini(n, have(inv, id) / maxi(1, int(r["in"][id])))
	return n

static func craft(inv: HazoInventory, r: Dictionary, tier = 0, times: int = 1,
		spill: Variant = null, bench: Variant = null) -> int:
	var made := 0
	for _i in times:
		if not missing(inv, r, tier, 1, bench).is_empty():
			break
		if spill == null and not _fits_after(inv, r):
			break
		var metal := ""
		if r.has("metal_out"):
			var src := StringName(r["metal_out"])
			metal = pick_metal(inv, src, int(r["in"].get(src, 1)))
		for id in r["in"]:
			remove(inv, id, int(r["in"][id]), metal if StringName(id) == StringName(r.get("metal_out", &"")) else "")
		var left := inv.add(r["out"], int(r["n"]), metal)
		if left > 0 and spill is Array:
			(spill as Array).append([r["out"], left, metal])
		var also: Dictionary = r.get("also", {})
		for id in also:
			var more := inv.add(id, int(also[id]))
			if more > 0 and spill is Array:
				(spill as Array).append([id, more])
		made += 1
	return made

static func _fits_after(inv: HazoInventory, r: Dictionary) -> bool:
	var probe := HazoInventory.new()
	probe.from_wire(inv.to_wire())
	for id in r["in"]:
		remove(probe, id, int(r["in"][id]))
	if probe.add(r["out"], int(r["n"])) > 0:
		return false
	var also: Dictionary = r.get("also", {})
	for id in also:
		if probe.add(id, int(also[id])) > 0:
			return false
	return true

static func have(inv: HazoInventory, id: StringName) -> int:
	if id == &"water" or id == &"fresh_water":
		return water_units(inv, id == &"fresh_water")
	if id == &"oil":
		return inv.count_of(&"crude_oil") + inv.count_of(&"whale_oil")
	if is_metal_input(id):
		var best := 0
		var counts := metal_counts(inv, id)
		for k in counts:
			best = maxi(best, int(counts[k]))
		return best
	return inv.count_of(id)

static func base_of(id: StringName) -> StringName:
	var s := str(id)
	var i := s.find(":")
	return StringName(s.substr(0, i)) if i >= 0 else id

static func is_metal_input(id: StringName) -> bool:
	return str(id).contains(":")

static func metals_allowed(id: StringName) -> PackedStringArray:
	var s := str(id)
	var i := s.find(":")
	if i < 0 or s.substr(i + 1) == "*":
		return PackedStringArray()
	return s.substr(i + 1).split(",")

static func metal_counts(inv: HazoInventory, id: StringName) -> Dictionary:
	var base := base_of(id)
	var allowed := metals_allowed(id)
	var out := {}
	for a in [inv.hotbar, inv.bag]:
		for s in a:
			if s.is_empty() or s["id"] != base or str(s.get("m", "")) == "":
				continue
			var m := str(s["m"])
			if allowed.is_empty() or allowed.has(m):
				out[m] = int(out.get(m, 0)) + int(s["n"])
	return out

static func pick_metal(inv: HazoInventory, id: StringName, need: int) -> String:
	var counts := metal_counts(inv, id)
	var base := base_of(id)
	for a in [inv.hotbar, inv.bag]:
		for s in a:
			if s.is_empty() or s["id"] != base:
				continue
			var m := str(s.get("m", ""))
			if int(counts.get(m, 0)) >= need:
				return m
	return ""

static func input_name(id: StringName) -> String:
	if id == &"oil":
		return "Oil"
	var base := HazoItems.display_name(base_of(id))
	var names := PackedStringArray()
	for k in metals_allowed(id):
		names.append(HazoAlloys.common_name(k))
	return base if names.is_empty() else " or ".join(names) + " " + base

static func water_units(inv: HazoInventory, fresh_only: bool) -> int:
	var total := 0
	for a in [inv.hotbar, inv.bag]:
		for s in a:
			if s.is_empty():
				continue
			if s["id"] == &"cup_of_water":
				total += int(s["n"])
				continue
			var f := HazoItems.pitcher_fill(s["id"])
			if int(f[0]) > 0 and not (fresh_only and bool(f[1])):
				total += int(f[0])
	return total

static func take_water(inv: HazoInventory, n: int, fresh_only: bool) -> int:
	var left := n
	for pass_ in ["sea", "fresh", "cup"]:
		if pass_ == "sea" and fresh_only:
			continue
		while left > 0:
			var best: Dictionary = {}
			var best_fill := 99
			for a in [inv.bag, inv.hotbar]:
				for s in a:
					if s.is_empty():
						continue
					if pass_ == "cup":
						if s["id"] == &"cup_of_water":
							best = s
							best_fill = 0
						continue
					var f := HazoItems.pitcher_fill(s["id"])
					if int(f[0]) > 0 and bool(f[1]) == (pass_ == "sea") and int(f[0]) < best_fill:
						best = s
						best_fill = int(f[0])
			if best.is_empty():
				break
			if pass_ == "cup":
				best["n"] = int(best["n"]) - 1
				var was_last := int(best["n"]) <= 0
				if was_last:
					best["id"] = &"cup"
					best["n"] = 1
				else:
					var spill := inv.add(&"cup", 1)
					if spill > 0:
						best["n"] = int(best["n"]) + 1
						break
			else:
				var f := HazoItems.pitcher_fill(best["id"])
				best["id"] = HazoItems.pitcher_id(int(f[0]) - 1, bool(f[1]))
			left -= 1
	if left != n:
		inv.changed.emit()
	return n - left

static func remove(inv: HazoInventory, id: StringName, n: int, metal := "") -> int:
	if id == &"water" or id == &"fresh_water":
		return take_water(inv, n, id == &"fresh_water")
	if id == &"oil":
		var got := remove(inv, &"crude_oil", n)
		return got + (remove(inv, &"whale_oil", n - got) if got < n else 0)
	if is_metal_input(id):
		if metal == "":
			metal = pick_metal(inv, id, n)
		return _remove_metal(inv, base_of(id), n, metal)
	var left := n
	for c in [HazoInventory.Place.BAG, HazoInventory.Place.HOTBAR]:
		var a := inv.slots(c)
		for i in range(a.size() - 1, -1, -1):
			if left <= 0:
				break
			if not a[i].is_empty() and a[i]["id"] == id:
				left -= int(inv.take(c, i, left).get("n", 0))
	return n - left

static func _remove_metal(inv: HazoInventory, id: StringName, n: int, metal: String) -> int:
	var left := n
	for c in [HazoInventory.Place.BAG, HazoInventory.Place.HOTBAR]:
		var a := inv.slots(c)
		for i in range(a.size() - 1, -1, -1):
			if left <= 0:
				break
			if not a[i].is_empty() and a[i]["id"] == id and str(a[i].get("m", "")) == metal:
				left -= int(inv.take(c, i, left).get("n", 0))
	return n - left
