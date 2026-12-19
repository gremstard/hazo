class_name HazoStorage
extends RefCounted

const K := HazoItems.Kind

const BOXES := {
	&"woven_basket": {"slots": 6, "size": Vector3(0.5, 0.36, 0.5), "hp": 80.0},
	&"stick_crate": {"slots": 9, "size": Vector3(0.6, 0.42, 0.6), "hp": 150.0},
	&"wooden_box": {"slots": 12, "size": Vector3(0.7, 0.5, 0.5), "hp": 300.0},
	&"wooden_chest": {"slots": 20, "size": Vector3(1.0, 0.6, 0.6), "hp": 500.0},
	&"scrap_crate": {"slots": 24, "size": Vector3(0.9, 0.7, 0.7), "hp": 1000.0},
	&"scrap_locker": {"slots": 30, "size": Vector3(0.6, 1.8, 0.5), "hp": 1200.0},
}

const C_LOCK := Color(0.78, 0.64, 0.22)

const DESC := {
	&"woven_basket": "A woven basket. Holds six slots of things. Place it, then open it with E.",
	&"stick_crate": "Sticks tied into a crate. Holds nine slots of things.",
	&"wooden_box": "A small wooden box. Holds twelve slots of things.",
	&"wooden_chest": "A wooden chest. Holds twenty slots of things.",
	&"scrap_crate": "A crate of scrap sheet. Holds twenty-four slots of things.",
	&"scrap_locker": "A tall scrap locker. Holds thirty slots of things.",
}

const RECIPES := [
	{"id": "woven_basket", "out": &"woven_basket", "n": 1,
			"in": {&"large_weave": 2, &"string": 4}, "t": 5.0},
	{"id": "stick_crate", "out": &"stick_crate", "n": 1,
			"in": {&"stick": 16, &"string": 6}, "t": 6.0},
	{"id": "wooden_box", "out": &"wooden_box", "n": 1,
			"in": {&"wood": 12, &"pole": 2, &"string": 2}, "tools": [&"hammer"], "station": true, "t": 7.0},
	{"id": "wooden_chest", "out": &"wooden_chest", "n": 1,
			"in": {&"wood": 24, &"pole": 4, &"string": 4}, "tools": [&"hammer"], "station": true, "t": 10.0},
	{"id": "scrap_crate", "out": &"scrap_crate", "n": 1,
			"in": {&"scrap_sheet": 4, &"pipe": 2, &"nails": 4}, "tools": [&"hammer"], "station": 2, "t": 10.0},
	{"id": "scrap_locker", "out": &"scrap_locker", "n": 1,
			"in": {&"scrap_sheet": 6, &"pipe": 4, &"nails": 8}, "tools": [&"hammer"], "station": 2, "t": 14.0},
]

static func is_storage(type: StringName) -> bool:
	return BOXES.has(type)

static func slot_count(type: StringName) -> int:
	return int(BOXES[type]["slots"]) if BOXES.has(type) else 0

static func fresh(type: StringName) -> Dictionary:
	var slots := []
	for _i in slot_count(type):
		slots.append({})
	return {"slots": slots, "locked": false}

static func may_open(p: Dictionary, who: String) -> bool:
	return not bool(p.get("locked", false)) or (not who.is_empty() and str(p.get("owner", "")) == who)

static func defs() -> Dictionary:
	var place: Dictionary = HazoItems._PLACE
	var out := {}
	var wd := HazoItems.C_WOOD
	var wdk := HazoItems.C_WOOD_DARK
	var sc := HazoScrap.C_SCRAP
	var b: Vector3 = BOXES[&"woven_basket"]["size"]
	out[&"woven_basket"] = {"name": "Woven Basket", "kind": K.PLACEABLE, "stack": 1, "size": 0.4,
			"parts": [{"shape": "cyl", "r": b.x * 0.5, "h": b.y, "color": HazoItems.C_FIBER},
				{"shape": "cyl", "r": b.x * 0.52, "h": 0.04, "at": Vector3(0, b.y * 0.5 - 0.02, 0), "color": HazoItems.C_STRING}],
			"use": place}
	b = BOXES[&"stick_crate"]["size"]
	var sticks := [{"shape": "box", "size": b * Vector3(0.96, 0.96, 0.96), "color": wdk}]
	for i in 3:
		var y := (float(i) - 1.0) * b.y * 0.33
		for side in [-1.0, 1.0]:
			sticks.append({"shape": "box", "size": Vector3(b.x, 0.05, 0.05), "at": Vector3(0, y, b.z * 0.5 * side), "color": HazoItems.C_WOOD_LIGHT})
			sticks.append({"shape": "box", "size": Vector3(0.05, 0.05, b.z), "at": Vector3(b.x * 0.5 * side, y, 0), "color": HazoItems.C_WOOD_LIGHT})
	out[&"stick_crate"] = {"name": "Stick Crate", "kind": K.PLACEABLE, "stack": 1, "size": 0.45,
			"parts": sticks, "use": place}
	b = BOXES[&"wooden_box"]["size"]
	out[&"wooden_box"] = {"name": "Wooden Box", "kind": K.PLACEABLE, "stack": 1, "size": 0.5,
			"parts": [{"shape": "box", "size": b * Vector3(1, 0.8, 1), "at": Vector3(0, -b.y * 0.1, 0), "color": wd},
				{"shape": "box", "size": b * Vector3(1.02, 0.2, 1.02), "at": Vector3(0, b.y * 0.4, 0), "color": wdk}],
			"use": place}
	b = BOXES[&"wooden_chest"]["size"]
	out[&"wooden_chest"] = {"name": "Wooden Chest", "kind": K.PLACEABLE, "stack": 1, "size": 0.6,
			"parts": [{"shape": "box", "size": b * Vector3(1, 0.72, 1), "at": Vector3(0, -b.y * 0.14, 0), "color": wd},
				{"shape": "box", "size": b * Vector3(1.02, 0.28, 1.02), "at": Vector3(0, b.y * 0.36, 0), "color": wdk},
				{"shape": "box", "size": Vector3(0.05, b.y * 0.9, 0.04), "at": Vector3(b.x * 0.35, 0, b.z * 0.5), "color": HazoScrap.C_DARK},
				{"shape": "box", "size": Vector3(0.05, b.y * 0.9, 0.04), "at": Vector3(-b.x * 0.35, 0, b.z * 0.5), "color": HazoScrap.C_DARK}],
			"use": place}
	b = BOXES[&"scrap_crate"]["size"]
	out[&"scrap_crate"] = {"name": "Scrap Crate", "kind": K.PLACEABLE, "stack": 1, "size": 0.6,
			"parts": [{"shape": "box", "size": b * Vector3(1, 0.85, 1), "at": Vector3(0, -b.y * 0.075, 0), "color": sc},
				{"shape": "box", "size": b * Vector3(1.03, 0.15, 1.03), "at": Vector3(0, b.y * 0.425, 0), "color": HazoScrap.C_RUST},
				{"shape": "box", "size": Vector3(b.x * 0.8, 0.04, 0.03), "at": Vector3(0, 0, b.z * 0.5), "color": HazoScrap.C_DARK}],
			"use": place}
	b = BOXES[&"scrap_locker"]["size"]
	var locker := [{"shape": "box", "size": b, "color": sc * 0.92},
		{"shape": "box", "size": Vector3(b.x * 0.9, b.y * 0.94, 0.02), "at": Vector3(0, 0, b.z * 0.5), "color": sc * 1.05},
		{"shape": "box", "size": Vector3(0.03, 0.16, 0.03), "at": Vector3(b.x * 0.32, 0, b.z * 0.5 + 0.02), "color": HazoScrap.C_DARK}]
	for i in 3:
		locker.append({"shape": "box", "size": Vector3(b.x * 0.5, 0.015, 0.025),
				"at": Vector3(0, b.y * 0.36 - i * 0.04, b.z * 0.5 + 0.01), "color": HazoScrap.C_DARK})
	out[&"scrap_locker"] = {"name": "Scrap Locker", "kind": K.PLACEABLE, "stack": 1, "size": 0.9,
			"parts": locker, "use": place}
	return out

static func padlock(size: Vector3) -> Node3D:
	var m := HazoItemModels.build([
		{"shape": "box", "size": Vector3(0.06, 0.05, 0.025), "color": C_LOCK},
		{"shape": "box", "size": Vector3(0.012, 0.04, 0.012), "at": Vector3(-0.018, 0.04, 0), "color": HazoScrap.C_STEEL},
		{"shape": "box", "size": Vector3(0.012, 0.04, 0.012), "at": Vector3(0.018, 0.04, 0), "color": HazoScrap.C_STEEL},
		{"shape": "box", "size": Vector3(0.048, 0.012, 0.012), "at": Vector3(0, 0.06, 0), "color": HazoScrap.C_STEEL}])
	var mi := MeshInstance3D.new()
	mi.name = "Padlock"
	mi.mesh = m
	mi.position = Vector3(0, minf(size.y * 0.3, 0.45), size.z * 0.5 + 0.015)
	return mi
