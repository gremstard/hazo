class_name HazoWriting
extends RefCounted

const K := HazoItems.Kind

const MAX_TEXT := 240

const C_GRAPHITE := Color(0.27, 0.28, 0.31)
const C_PAPER := Color(0.93, 0.91, 0.84)

static func defs() -> Dictionary:
	return {
		&"graphite": {"name": "Graphite", "kind": K.RESOURCE, "stack": 64, "size": 0.14,
			"parts": [{"shape": "box", "size": Vector3(0.075, 0.045, 0.06), "rot": Vector3(8, 30, 4), "color": C_GRAPHITE, "emit": 0.05},
				{"shape": "box", "size": Vector3(0.05, 0.03, 0.045), "at": Vector3(0.04, -0.008, 0.02), "rot": Vector3(-6, 60, 12), "color": C_GRAPHITE * 1.25, "emit": 0.05}]},
		&"pencil": {"name": "Pencil", "kind": K.TOOL, "stack": 1, "size": 0.18, "grip": 0.0,
			"parts": [{"shape": "cyl", "r": 0.007, "h": 0.16, "color": HazoItems.C_WOOD_LIGHT},
				{"shape": "blade", "r": 0.007, "h": 0.025, "at": Vector3(0, 0.092, 0), "color": HazoItems.C_WOOD_LIGHT * 1.1},
				{"shape": "blade", "r": 0.0025, "h": 0.01, "at": Vector3(0, 0.106, 0), "color": C_GRAPHITE}]},
		&"paper": {"name": "Paper", "kind": K.RESOURCE, "stack": 64, "size": 0.18,
			"parts": [{"shape": "box", "size": Vector3(0.15, 0.004, 0.2), "rot": Vector3(0, 6, 0), "color": C_PAPER}]},
		&"note": {"name": "Note", "kind": K.RESOURCE, "stack": 1, "size": 0.18,
			"parts": [{"shape": "box", "size": Vector3(0.15, 0.004, 0.2), "rot": Vector3(0, 6, 0), "color": C_PAPER},
				{"shape": "box", "size": Vector3(0.1, 0.005, 0.005), "at": Vector3(0, 0.002, 0.05), "color": C_GRAPHITE},
				{"shape": "box", "size": Vector3(0.11, 0.005, 0.005), "at": Vector3(0, 0.002, 0.02), "color": C_GRAPHITE},
				{"shape": "box", "size": Vector3(0.07, 0.005, 0.005), "at": Vector3(-0.02, 0.002, -0.01), "color": C_GRAPHITE}]},
	}

const DESC := {
	&"graphite": "Soft grey carbon from the caves. A pencil's lead, and in a crucible it stands in for a nugget like coal.",
	&"pencil": "Wood around a stick of graphite. With one on you, you can write on paper.",
	&"paper": "A sheet shaved from wood. Write on it with a pencil, or drop an ingot you know onto it to write its recipe.",
	&"note": "Something written down.",
}

const RECIPES := [
	{"id": "pencil", "out": &"pencil", "n": 1, "in": {&"wood": 1, &"graphite": 1},
			"tools": [&"sharpener"], "t": 3.0},
	{"id": "paper", "out": &"paper", "n": 3, "in": {&"wood": 1},
			"tools": [&"sharpener"], "t": 3.0},
]

static func can_write(inv: HazoInventory) -> bool:
	return inv != null and inv.count_of(&"pencil") > 0

static func clean_text(raw: String) -> String:
	var s := raw.strip_edges().replace("\t", " ").replace("\r", "")
	var out := ""
	for ch in s:
		if ch == "\n" or ch.unicode_at(0) >= 32:
			out += ch
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.substr(0, MAX_TEXT).strip_edges()
