class_name HazoCrafting
extends RefCounted

const STATION_REACH := 3.5

const RECIPES := [
	{"id": "string", "out": &"string", "n": 1, "in": {&"fiber": 3}},
	{"id": "weave_patch", "out": &"weave_patch", "n": 1, "in": {&"fiber": 4}},
	{"id": "large_weave", "out": &"large_weave", "n": 1, "in": {&"weave_patch": 12}},
	{"id": "stick_branch", "out": &"stick", "n": 1, "in": {&"branch": 1}},
	{"id": "stick_wood", "out": &"stick", "n": 1, "in": {&"wood": 2}},
	{"id": "stick_shaft", "out": &"stick", "n": 4, "in": {&"shaft": 1}},
	{"id": "shaft_branch", "out": &"shaft", "n": 1, "in": {&"branch": 3}},
	{"id": "shaft_sticks", "out": &"shaft", "n": 1, "in": {&"stick": 8}},
	{"id": "shaft_wood", "out": &"shaft", "n": 1, "in": {&"wood": 5}},
	{"id": "pole_wood", "out": &"pole", "n": 1, "in": {&"wood": 8}},
	{"id": "cobble_stone", "out": &"cobble", "n": 5, "in": {&"stone": 1}},
	{"id": "stone_cobble", "out": &"stone", "n": 1, "in": {&"cobble": 7}},
	{"id": "hammer", "out": &"hammer", "n": 1, "in": {&"shaft": 1, &"wood": 10}},
	{"id": "crude_workstation", "out": &"crude_workstation", "n": 1,
			"in": {&"stone": 20, &"string": 4, &"pole": 2}},
	{"id": "knife", "out": &"knife", "n": 1,
			"in": {&"sharpened_pebble": 1, &"string": 2, &"stick": 1}},
	{"id": "pole_branch", "out": &"pole", "n": 1, "in": {&"branch": 2},
			"tools": [&"hammer"], "station": true},
	{"id": "cobble_pebble", "out": &"cobble", "n": 1, "in": {&"pebble": 3},
			"tools": [&"hammer"], "station": true},
	{"id": "sharpened_cobble", "out": &"sharpened_cobble", "n": 1, "in": {&"cobble": 1},
			"tools": [&"sharpener"], "station": true},
	{"id": "sharpened_pebble", "out": &"sharpened_pebble", "n": 1, "in": {&"pebble": 1},
			"tools": [&"sharpener"], "station": true},
	{"id": "sharpener", "out": &"sharpener", "n": 1, "in": {&"quartz": 2},
			"tools": [&"hammer", &"rock"], "station": true},
	{"id": "flattened_cobble", "out": &"flattened_cobble", "n": 1, "in": {&"cobble": 1},
			"tools": [&"hammer", &"sharpener"], "station": true},
	{"id": "large_hammer", "out": &"large_hammer", "n": 1,
			"in": {&"shaft": 1, &"string": 2, &"flattened_cobble": 1}, "station": true},
	{"id": "crude_pick", "out": &"crude_pick", "n": 1,
			"in": {&"shaft": 1, &"string": 2, &"sharpened_cobble": 1}, "station": true},
	{"id": "doublehammer", "out": &"doublehammer", "n": 1,
			"in": {&"shaft": 1, &"string": 3, &"flattened_cobble": 2}, "station": true},
	{"id": "cutter_axe", "out": &"cutter_axe", "n": 1,
			"in": {&"shaft": 1, &"string": 3, &"sharpened_cobble": 2}, "station": true},
	{"id": "crude_axe", "out": &"crude_axe", "n": 1,
			"in": {&"shaft": 1, &"string": 3, &"sharpened_cobble": 1, &"flattened_cobble": 1},
			"station": true},
	{"id": "crude_pike", "out": &"crude_pike", "n": 1,
			"in": {&"pole": 1, &"string": 2, &"sharpened_pebble": 1}, "station": true},
	{"id": "crude_dart", "out": &"crude_dart", "n": 1,
			"in": {&"shaft": 1, &"string": 2, &"sharpened_pebble": 1}, "station": true},
	{"id": "mini_pick", "out": &"mini_pick", "n": 1,
			"in": {&"stick": 1, &"string": 1, &"sharpened_pebble": 1}, "station": true},
	{"id": "wood_wall", "out": &"wood_wall", "n": 1, "in": {&"pole": 4, &"large_weave": 2}},
	{"id": "wood_foundation", "out": &"wood_foundation", "n": 1,
			"in": {&"pole": 8, &"shaft": 8, &"string": 10, &"large_weave": 1}},
	{"id": "wood_ceiling", "out": &"wood_ceiling", "n": 1,
			"in": {&"pole": 4, &"shaft": 6, &"string": 5, &"large_weave": 2}},
	{"id": "wooden_door", "out": &"wooden_door", "n": 1,
			"in": {&"pole": 1, &"shaft": 4, &"string": 6, &"large_weave": 2}},
]

static func recipe(id: String) -> Dictionary:
	for r in RECIPES:
		if r["id"] == id:
			return r
	return {}

static func missing(inv: HazoInventory, r: Dictionary, at_station: bool, times: int = 1) -> Dictionary:
	var out := {}
	var short := {}
	for id in r["in"]:
		var need := int(r["in"][id]) * times
		var have := inv.count_of(id)
		if have < need:
			short[id] = need - have
	if not short.is_empty():
		out["items"] = short
	var tools := []
	for t in r.get("tools", []):
		if inv.count_of(t) <= 0:
			tools.append(t)
	if not tools.is_empty():
		out["tools"] = tools
	if r.get("station", false) and not at_station:
		out["station"] = true
	return out

static func how_many(inv: HazoInventory, r: Dictionary, cap: int = 99) -> int:
	var n := cap
	for id in r["in"]:
		n = mini(n, inv.count_of(id) / maxi(1, int(r["in"][id])))
	return n

static func craft(inv: HazoInventory, r: Dictionary, at_station: bool, times: int = 1) -> int:
	var made := 0
	for _i in times:
		if not missing(inv, r, at_station).is_empty():
			break
		if not _fits_after(inv, r):
			break
		for id in r["in"]:
			remove(inv, id, int(r["in"][id]))
		inv.add(r["out"], int(r["n"]))
		made += 1
	return made

static func _fits_after(inv: HazoInventory, r: Dictionary) -> bool:
	var probe := HazoInventory.new()
	probe.from_wire(inv.to_wire())
	for id in r["in"]:
		remove(probe, id, int(r["in"][id]))
	return probe.fits(r["out"], int(r["n"]))

static func remove(inv: HazoInventory, id: StringName, n: int) -> int:
	var left := n
	for c in [HazoInventory.Place.BAG, HazoInventory.Place.HOTBAR]:
		var a := inv.slots(c)
		for i in range(a.size() - 1, -1, -1):
			if left <= 0:
				break
			if not a[i].is_empty() and a[i]["id"] == id:
				left -= int(inv.take(c, i, left).get("n", 0))
	return n - left
