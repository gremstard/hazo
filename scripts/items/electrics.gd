class_name HazoElectrics
extends RefCounted

const K := HazoItems.Kind
const C_RUBBER := Color(0.13, 0.13, 0.14)
const C_COPPER := Color(0.82, 0.50, 0.26)
const C_STEEL := Color(0.80, 0.82, 0.86)
const C_SCRAP := Color(0.55, 0.56, 0.55)
const C_DARK := Color(0.17, 0.18, 0.20)
const C_BOARD := Color(0.10, 0.34, 0.22)
const C_PARTS := Color(0.20, 0.30, 0.52)
const C_GLASS := Color(0.95, 0.93, 0.80)
const C_RED := Color(0.72, 0.15, 0.12)
const C_HAZARD := Color(0.95, 0.74, 0.14)
const C_TAPE := Color(0.62, 0.64, 0.66)
const C_OIL := Color(0.14, 0.10, 0.06)
const C_IN := Color(0.85, 0.12, 0.10)
const C_OUT := Color(0.06, 0.06, 0.07)

const _LAY := {"primary": {"act": "link", "cd": 0.15}, "secondary": {"act": "unlink", "cd": 0.25}}

const OIL := {&"whale_oil": 300.0, &"crude_oil": 120.0}

const DEVICES := {
	&"bulb_holder": {"size": Vector3(0.16, 0.16, 0.16),
			"ports": {"in": Vector3(-0.07, -0.06, 0), "out": Vector3(0.07, -0.06, 0)}},
	&"switch": {"size": Vector3(0.1, 0.05, 0.16),
			"ports": {"in": Vector3(0, -0.01, -0.07), "out": Vector3(0, -0.01, 0.07)}},
	&"button": {"size": Vector3(0.1, 0.05, 0.14),
			"ports": {"in": Vector3(0, -0.01, -0.06), "out": Vector3(0, -0.01, 0.06)}},
	&"splitter": {"size": Vector3(0.28, 0.07, 0.2),
			"ports": {"in": Vector3(-0.13, 0, 0), "out1": Vector3(0.13, 0, -0.075),
				"out2": Vector3(0.13, 0, -0.025), "out3": Vector3(0.13, 0, 0.025),
				"out4": Vector3(0.13, 0, 0.075)}},
	&"merger": {"size": Vector3(0.28, 0.07, 0.2),
			"ports": {"in1": Vector3(-0.13, 0, -0.075), "in2": Vector3(-0.13, 0, -0.025),
				"in3": Vector3(-0.13, 0, 0.025), "in4": Vector3(-0.13, 0, 0.075),
				"out": Vector3(0.13, 0, 0)}},
	&"battery_module": {"size": Vector3(0.4, 0.26, 0.3),
			"ports": {"in": Vector3(-0.2, 0.05, 0), "out": Vector3(0.2, 0.05, 0)}},
	&"generator": {"size": Vector3(1.0, 0.7, 0.6),
			"ports": {"out": Vector3(0.5, 0.05, 0.1)}},
	&"grinder": {"size": Vector3(0.9, 1.1, 0.8), "ports": {}},
}

const MOUNTED := [&"bulb_holder", &"switch", &"button", &"splitter", &"merger"]

const SLOTS := {&"bulb_holder": ["bulb"], &"generator": ["oil", "oil"]}

static func is_device(type: StringName) -> bool:
	return DEVICES.has(type)

static func ports(type: StringName) -> Dictionary:
	return DEVICES.get(type, {}).get("ports", {})

static func is_input(port: String) -> bool:
	return port.begins_with("in")

static func has_slots(type: StringName) -> bool:
	return SLOTS.has(type)

static func fresh(type: StringName) -> Dictionary:
	var p := {}
	if SLOTS.has(type):
		var slots := []
		for _r in SLOTS[type]:
			slots.append({})
		p["slots"] = slots
	match type:
		&"switch":
			p["on"] = false
		&"battery_module":
			p["charge"] = 0.0
		&"generator":
			p["burn"] = 0.0
	return p

static func accepts(type: StringName, i: int, id: StringName) -> bool:
	var r: Array = SLOTS.get(type, [])
	if i < 0 or i >= r.size():
		return false
	match str(r[i]):
		"bulb":
			return id == &"old_bulb"
		"oil":
			return OIL.has(id)
	return false

static func hints(type: StringName) -> Array:
	var out := []
	for r in SLOTS.get(type, []):
		out.append({"bulb": "bulb", "oil": "oil"}.get(str(r), ""))
	return out

static func ghosts(type: StringName) -> Array:
	var out := []
	for r in SLOTS.get(type, []):
		out.append({"bulb": &"old_bulb", "oil": &"whale_oil"}.get(str(r), &""))
	return out

static func _nubs(type: StringName) -> Array:
	var out := []
	var pp: Dictionary = DEVICES[type]["ports"]
	for k in pp:
		out.append({"shape": "ball", "r": 0.016 if MOUNTED.has(type) else 0.024, "at": pp[k],
				"color": C_IN if is_input(k) else C_OUT})
	return out

static func defs() -> Dictionary:
	return {
		&"wires": {"name": "Wires", "kind": K.RESOURCE, "stack": 64, "size": 0.2,
				"parts": [{"shape": "ring", "r": 0.07, "t": 0.012, "color": C_RED},
					{"shape": "ring", "r": 0.06, "t": 0.012, "at": Vector3(0, 0.015, 0), "color": C_RUBBER},
					{"shape": "ring", "r": 0.065, "t": 0.012, "at": Vector3(0, 0.03, 0), "rot": Vector3(8, 0, 0), "color": C_RED * 0.9},
					{"shape": "cyl", "r": 0.004, "h": 0.05, "at": Vector3(0.07, 0.02, 0), "rot": Vector3(0, 0, 60), "color": C_COPPER}]},
		&"electric_parts": {"name": "Electric Parts", "kind": K.RESOURCE, "stack": 64, "size": 0.14,
				"parts": [{"shape": "box", "size": Vector3(0.12, 0.01, 0.08), "color": C_PARTS},
					{"shape": "cyl", "r": 0.012, "h": 0.03, "at": Vector3(-0.03, 0.02, 0.0), "color": C_DARK},
					{"shape": "box", "size": Vector3(0.03, 0.012, 0.02), "at": Vector3(0.03, 0.012, -0.02), "color": C_DARK},
					{"shape": "cyl", "r": 0.006, "h": 0.03, "at": Vector3(0.03, 0.02, 0.02), "color": C_COPPER}]},
		&"circuitry": {"name": "Circuitry", "kind": K.RESOURCE, "stack": 64, "size": 0.16,
				"parts": [{"shape": "box", "size": Vector3(0.16, 0.01, 0.11), "color": C_BOARD},
					{"shape": "box", "size": Vector3(0.14, 0.012, 0.006), "at": Vector3(0, 0.002, -0.03), "color": C_COPPER},
					{"shape": "box", "size": Vector3(0.006, 0.012, 0.09), "at": Vector3(0.04, 0.002, 0), "color": C_COPPER},
					{"shape": "box", "size": Vector3(0.04, 0.01, 0.04), "at": Vector3(-0.03, 0.01, 0.02), "color": C_DARK}]},
		&"resistor": {"name": "Resistor", "kind": K.RESOURCE, "stack": 64, "size": 0.1,
				"parts": [{"shape": "cyl", "r": 0.008, "h": 0.04, "rot": Vector3(0, 0, 90), "color": Color(0.85, 0.75, 0.55)},
					{"shape": "cyl", "r": 0.0085, "h": 0.005, "at": Vector3(-0.01, 0, 0), "rot": Vector3(0, 0, 90), "color": C_RED},
					{"shape": "cyl", "r": 0.0085, "h": 0.005, "at": Vector3(0.008, 0, 0), "rot": Vector3(0, 0, 90), "color": C_DARK},
					{"shape": "cyl", "r": 0.002, "h": 0.1, "rot": Vector3(0, 0, 90), "color": C_STEEL}]},
		&"transformer": {"name": "Transformer", "kind": K.RESOURCE, "stack": 16, "size": 0.14,
				"parts": [{"shape": "box", "size": Vector3(0.12, 0.1, 0.05), "color": C_SCRAP * 0.8},
					{"shape": "cyl", "r": 0.032, "h": 0.06, "at": Vector3(-0.03, 0, 0), "color": C_COPPER},
					{"shape": "cyl", "r": 0.032, "h": 0.06, "at": Vector3(0.03, 0, 0), "color": C_COPPER * 0.9}]},
		&"inductor": {"name": "Inductor", "kind": K.RESOURCE, "stack": 64, "size": 0.07,
				"parts": [{"shape": "ring", "r": 0.025, "t": 0.012, "color": C_COPPER},
					{"shape": "ring", "r": 0.025, "t": 0.006, "at": Vector3(0, 0.003, 0), "color": C_DARK}]},
		&"capacitor": {"name": "Capacitor", "kind": K.RESOURCE, "stack": 64, "size": 0.07,
				"parts": [{"shape": "cyl", "r": 0.014, "h": 0.04, "color": Color(0.16, 0.30, 0.62)},
					{"shape": "cyl", "r": 0.0145, "h": 0.004, "at": Vector3(0, 0.021, 0), "color": C_STEEL},
					{"shape": "cyl", "r": 0.002, "h": 0.03, "at": Vector3(-0.005, -0.03, 0), "color": C_STEEL},
					{"shape": "cyl", "r": 0.002, "h": 0.03, "at": Vector3(0.005, -0.03, 0), "color": C_STEEL}]},
		&"diode": {"name": "Diode", "kind": K.RESOURCE, "stack": 64, "size": 0.08,
				"parts": [{"shape": "cyl", "r": 0.006, "h": 0.024, "rot": Vector3(0, 0, 90), "color": C_DARK},
					{"shape": "cyl", "r": 0.0065, "h": 0.004, "at": Vector3(0.008, 0, 0), "rot": Vector3(0, 0, 90), "color": C_STEEL},
					{"shape": "cyl", "r": 0.0015, "h": 0.08, "rot": Vector3(0, 0, 90), "color": C_STEEL}]},
		&"fuse": {"name": "Fuse", "kind": K.RESOURCE, "stack": 64, "size": 0.06,
				"parts": [{"shape": "cyl", "r": 0.008, "h": 0.04, "rot": Vector3(0, 0, 90), "color": C_GLASS, "emit": 0.1},
					{"shape": "cyl", "r": 0.009, "h": 0.01, "at": Vector3(-0.022, 0, 0), "rot": Vector3(0, 0, 90), "color": C_STEEL},
					{"shape": "cyl", "r": 0.009, "h": 0.01, "at": Vector3(0.022, 0, 0), "rot": Vector3(0, 0, 90), "color": C_STEEL}]},
		&"old_bulb": {"name": "Old Bulb", "kind": K.RESOURCE, "stack": 16, "size": 0.12,
				"parts": [{"shape": "ball", "r": 0.04, "at": Vector3(0, 0.03, 0), "color": C_GLASS, "emit": 0.15},
					{"shape": "cyl", "r": 0.018, "h": 0.035, "at": Vector3(0, -0.025, 0), "color": C_STEEL * 0.8}]},

		&"rubber": {"name": "Rubber", "kind": K.RESOURCE, "stack": 64, "size": 0.16,
				"parts": [{"shape": "box", "size": Vector3(0.16, 0.025, 0.1), "rot": Vector3(0, 12, 4), "color": C_RUBBER},
					{"shape": "box", "size": Vector3(0.1, 0.022, 0.07), "at": Vector3(0.02, 0.02, 0.01), "rot": Vector3(0, -20, 0), "color": C_RUBBER * 1.3}]},
		&"duck_tape": {"name": "Duck Tape", "kind": K.RESOURCE, "stack": 16, "size": 0.12,
				"parts": [{"shape": "ring", "r": 0.05, "t": 0.022, "color": C_TAPE},
					{"shape": "box", "size": Vector3(0.05, 0.003, 0.04), "at": Vector3(0.07, -0.01, 0), "color": C_TAPE * 0.9}]},
		&"screws": {"name": "Screws", "kind": K.RESOURCE, "stack": 100, "size": 0.06,
				"parts": [{"shape": "cyl", "r": 0.004, "h": 0.05, "rot": Vector3(0, 0, 80), "color": C_STEEL},
					{"shape": "cyl", "r": 0.008, "h": 0.004, "at": Vector3(-0.025, 0.004, 0), "rot": Vector3(0, 0, 80), "color": C_STEEL},
					{"shape": "cyl", "r": 0.004, "h": 0.05, "at": Vector3(0, 0.01, 0.015), "rot": Vector3(0, 40, 85), "color": C_STEEL * 0.9},
					{"shape": "cyl", "r": 0.008, "h": 0.004, "at": Vector3(-0.02, 0.012, 0.03), "rot": Vector3(0, 40, 85), "color": C_STEEL * 0.9}]},
		&"spring": {"name": "Spring", "kind": K.RESOURCE, "stack": 64, "size": 0.08,
				"parts": [{"shape": "ring", "r": 0.018, "t": 0.004, "color": C_STEEL},
					{"shape": "ring", "r": 0.018, "t": 0.004, "at": Vector3(0, 0.012, 0), "color": C_STEEL},
					{"shape": "ring", "r": 0.018, "t": 0.004, "at": Vector3(0, 0.024, 0), "color": C_STEEL},
					{"shape": "ring", "r": 0.018, "t": 0.004, "at": Vector3(0, 0.036, 0), "color": C_STEEL},
					{"shape": "ring", "r": 0.018, "t": 0.004, "at": Vector3(0, 0.048, 0), "color": C_STEEL}]},
		&"crude_oil": {"name": "Crude Oil", "kind": K.RESOURCE, "stack": 100, "size": 0.24,
				"parts": [{"shape": "cyl", "r": 0.07, "h": 0.2, "color": C_DARK},
					{"shape": "cyl", "r": 0.072, "h": 0.04, "at": Vector3(0, 0.03, 0), "color": C_OIL},
					{"shape": "cyl", "r": 0.02, "h": 0.03, "at": Vector3(0.03, 0.11, 0), "color": C_DARK * 1.4}]},

		&"alternator": {"name": "Alternator", "kind": K.RESOURCE, "stack": 8, "size": 0.2,
				"parts": [{"shape": "cyl", "r": 0.07, "h": 0.1, "rot": Vector3(0, 0, 90), "color": C_SCRAP},
					{"shape": "cyl", "r": 0.06, "h": 0.03, "at": Vector3(-0.06, 0, 0), "rot": Vector3(0, 0, 90), "color": C_SCRAP * 0.8},
					{"shape": "cyl", "r": 0.04, "h": 0.02, "at": Vector3(0.07, 0, 0), "rot": Vector3(0, 0, 90), "color": C_DARK},
					{"shape": "box", "size": Vector3(0.03, 0.03, 0.03), "at": Vector3(0, 0.075, 0), "color": C_COPPER}]},
		&"fuel_can": {"name": "Fuel Can", "kind": K.RESOURCE, "stack": 4, "size": 0.4,
				"parts": [{"shape": "box", "size": Vector3(0.28, 0.36, 0.14), "color": C_RED},
					{"shape": "box", "size": Vector3(0.14, 0.03, 0.04), "at": Vector3(-0.04, 0.2, 0), "color": C_RED * 0.8},
					{"shape": "cyl", "r": 0.02, "h": 0.06, "at": Vector3(0.1, 0.2, 0), "rot": Vector3(0, 0, -30), "color": C_DARK}]},
		&"small_engine": {"name": "Small Engine", "kind": K.RESOURCE, "stack": 4, "size": 0.36,
				"parts": [{"shape": "box", "size": Vector3(0.24, 0.2, 0.2), "color": C_DARK},
					{"shape": "cyl", "r": 0.07, "h": 0.18, "at": Vector3(0, 0.16, 0), "color": C_SCRAP},
					{"shape": "box", "size": Vector3(0.18, 0.01, 0.16), "at": Vector3(0, 0.2, 0), "color": C_SCRAP * 0.85},
					{"shape": "cyl", "r": 0.05, "h": 0.04, "at": Vector3(0.14, 0, 0), "rot": Vector3(0, 0, 90), "color": C_RED}]},

		&"bare_copper_wire": {"name": "Bare Copper Wire", "kind": K.RESOURCE, "stack": 64, "size": 0.14,
				"parts": [{"shape": "ring", "r": 0.06, "t": 0.006, "color": C_COPPER},
					{"shape": "ring", "r": 0.055, "t": 0.006, "at": Vector3(0, 0.01, 0), "color": C_COPPER * 1.08},
					{"shape": "ring", "r": 0.058, "t": 0.006, "at": Vector3(0, 0.02, 0), "color": C_COPPER * 0.92}]},
		&"copper_wire": {"name": "Copper Wire", "kind": K.TOOL, "stack": 100, "size": 0.18,
				"parts": [{"shape": "ring", "r": 0.07, "t": 0.012, "color": C_RUBBER},
					{"shape": "ring", "r": 0.065, "t": 0.012, "at": Vector3(0, 0.016, 0), "color": C_RUBBER * 1.3},
					{"shape": "cyl", "r": 0.005, "h": 0.04, "at": Vector3(0.075, 0.02, 0), "rot": Vector3(0, 0, 60), "color": C_COPPER}],
				"use": _LAY},
		&"item_pipe": {"name": "Item Pipe", "kind": K.TOOL, "stack": 100, "size": 0.5,
				"parts": [{"shape": "cyl", "r": 0.035, "h": 0.5, "rot": Vector3(0, 0, 90), "color": C_SCRAP * 0.9},
					{"shape": "cyl", "r": 0.042, "h": 0.05, "at": Vector3(0.22, 0, 0), "rot": Vector3(0, 0, 90), "color": C_RUBBER},
					{"shape": "cyl", "r": 0.042, "h": 0.05, "at": Vector3(-0.22, 0, 0), "rot": Vector3(0, 0, 90), "color": C_RUBBER}],
				"use": _LAY},

		&"bulb_holder": {"name": "Bulb Holder", "kind": K.PLACEABLE, "stack": 8, "size": 0.16,
				"parts": [{"shape": "cyl", "r": 0.075, "h": 0.03, "at": Vector3(0, -0.065, 0), "color": C_DARK},
					{"shape": "cyl", "r": 0.032, "h": 0.05, "at": Vector3(0, -0.03, 0), "color": C_STEEL * 0.75}] + _nubs(&"bulb_holder"),
				"use": HazoItems._PLACE},
		&"switch": {"name": "Switch", "kind": K.PLACEABLE, "stack": 8, "size": 0.16,
				"parts": [{"shape": "box", "size": Vector3(0.1, 0.02, 0.16), "at": Vector3(0, -0.015, 0), "color": Color(0.85, 0.83, 0.78)}] + _nubs(&"switch"),
				"use": HazoItems._PLACE},
		&"button": {"name": "Button", "kind": K.PLACEABLE, "stack": 8, "size": 0.14,
				"parts": [{"shape": "box", "size": Vector3(0.1, 0.02, 0.14), "at": Vector3(0, -0.015, 0), "color": C_DARK * 1.5}] + _nubs(&"button"),
				"use": HazoItems._PLACE},
		&"splitter": {"name": "Splitter", "kind": K.PLACEABLE, "stack": 8, "size": 0.28,
				"parts": [{"shape": "box", "size": Vector3(0.26, 0.06, 0.2), "color": C_SCRAP},
					{"shape": "box", "size": Vector3(0.08, 0.062, 0.2), "at": Vector3(-0.06, 0, 0), "color": C_HAZARD}] + _nubs(&"splitter"),
				"use": HazoItems._PLACE},
		&"merger": {"name": "Merger", "kind": K.PLACEABLE, "stack": 8, "size": 0.28,
				"parts": [{"shape": "box", "size": Vector3(0.26, 0.06, 0.2), "color": C_SCRAP},
					{"shape": "box", "size": Vector3(0.08, 0.062, 0.2), "at": Vector3(0.06, 0, 0), "color": C_PARTS}] + _nubs(&"merger"),
				"use": HazoItems._PLACE},
		&"battery_module": {"name": "Battery Module", "kind": K.PLACEABLE, "stack": 8, "size": 0.4,
				"parts": [{"shape": "box", "size": Vector3(0.38, 0.26, 0.3), "color": C_DARK},
					{"shape": "box", "size": Vector3(0.06, 0.262, 0.302), "at": Vector3(-0.1, 0, 0), "color": C_HAZARD},
					{"shape": "box", "size": Vector3(0.2, 0.02, 0.06), "at": Vector3(0.05, 0.12, 0.1), "color": C_TAPE}] + _nubs(&"battery_module"),
				"use": HazoItems._PLACE},
		&"generator": {"name": "Generator", "kind": K.PLACEABLE, "stack": 1, "size": 1.0,
				"parts": [{"shape": "box", "size": Vector3(1.0, 0.06, 0.6), "at": Vector3(0, -0.32, 0), "color": C_SCRAP * 0.7},
					{"shape": "box", "size": Vector3(0.42, 0.4, 0.4), "at": Vector3(-0.2, -0.09, 0), "color": C_DARK},
					{"shape": "cyl", "r": 0.16, "h": 0.36, "at": Vector3(0.26, -0.12, 0), "rot": Vector3(0, 0, 90), "color": C_SCRAP},
					{"shape": "box", "size": Vector3(0.5, 0.2, 0.36), "at": Vector3(-0.15, 0.2, 0), "color": C_RED},
					{"shape": "cyl", "r": 0.04, "h": 0.06, "at": Vector3(-0.25, 0.32, 0.08), "color": C_DARK},
					{"shape": "cyl", "r": 0.03, "h": 0.25, "at": Vector3(0.3, 0.1, -0.2), "color": C_SCRAP * 0.6}] + _nubs(&"generator"),
				"use": HazoItems._PLACE},
		&"grinder": {"name": "Grinder", "kind": K.PLACEABLE, "stack": 1, "size": 1.1,
				"parts": [{"shape": "box", "size": Vector3(0.9, 0.9, 0.8), "at": Vector3(0, -0.1, 0), "color": C_SCRAP * 0.8},
					{"shape": "cyl", "r": 0.32, "h": 0.06, "at": Vector3(0, 0.0, 0.41), "rot": Vector3(90, 0, 0), "color": C_STEEL * 0.8},
					{"shape": "cyl", "r": 0.1, "h": 0.08, "at": Vector3(0, 0.0, 0.43), "rot": Vector3(90, 0, 0), "color": C_DARK},
					{"shape": "box", "size": Vector3(0.6, 0.2, 0.6), "at": Vector3(0, 0.45, 0), "color": C_HAZARD},
					{"shape": "box", "size": Vector3(0.3, 0.3, 0.3), "at": Vector3(-0.28, -0.3, -0.25), "color": C_DARK}],
				"use": HazoItems._PLACE},
	}

const DESC := {
	&"wires": "Old insulated wire. Strip it with a sharpener at a workbench.",
	&"electric_parts": "A handful of small electric bits.",
	&"circuitry": "A board of printed circuits.",
	&"resistor": "A small resistor.",
	&"transformer": "A coil transformer.",
	&"inductor": "A copper coil on a ring.",
	&"capacitor": "A small capacitor.",
	&"diode": "Lets power through one way.",
	&"fuse": "A glass fuse.",
	&"old_bulb": "A light bulb from before. Put it in a bulb holder.",
	&"rubber": "A piece of rubber.",
	&"duck_tape": "A roll of tape. Holds anything together.",
	&"screws": "A handful of screws.",
	&"spring": "A small steel spring.",
	&"crude_oil": "Thick, dirty oil. Burns in a generator, not for long.",
	&"alternator": "Turns an engine's turning into power.",
	&"fuel_can": "A metal can for fuel.",
	&"small_engine": "A small engine from some machine.",
	&"bare_copper_wire": "Copper wire stripped of its rubber.",
	&"copper_wire": "Wire, a metre to each. Click a port to start, click to bend it, click another port to finish. Right click takes back a bend.",
	&"item_pipe": "Pipe, a metre to each. Run it from a grinder to the things it should guard. Right click takes back a bend.",
	&"bulb_holder": "Holds a bulb and lights it when power comes into its + (red). Power goes on out of its - (black). Goes on walls, floors and ceilings.",
	&"switch": "Lets power through when it's on. E flips it.",
	&"button": "Lets power through for a moment when pressed. E presses it.",
	&"splitter": "Power into one side comes out of all four on the other.",
	&"merger": "Power into any of the four sides comes out of the one.",
	&"battery_module": "Holds charge. Power into its + charges it; its - gives power while it has some. Stacks.",
	&"generator": "Burns oil and makes power, while something uses it.",
	&"grinder": "Guards the ground around it: nothing decays there, and only you can build there. Item pipes from it to other things guard the ground around them too.",
}

const RECIPES := [
	{"id": "strip_wires", "out": &"bare_copper_wire", "n": 1, "also": {&"rubber": 1},
			"in": {&"wires": 1}, "tools": [&"sharpener"], "station": 1, "t": 3.0},
	{"id": "copper_wire", "out": &"copper_wire", "n": 5,
			"in": {&"bare_copper_wire": 1, &"rubber": 1}, "station": 2, "t": 3.0},
	{"id": "item_pipe", "out": &"item_pipe", "n": 2,
			"in": {&"pipe": 1, &"rubber": 1}, "station": 2, "t": 4.0},
	{"id": "bulb_holder", "out": &"bulb_holder", "n": 1,
			"in": {&"electric_parts": 1, &"capacitor": 1, &"transformer": 1},
			"tools": [&"screwdriver"], "station": 2, "t": 6.0},
	{"id": "battery_module", "out": &"battery_module", "n": 1,
			"in": {&"transformer": 1, &"electric_parts": 1, &"duck_tape": 1, &"refit_battery": 2},
			"station": 2, "t": 8.0},
	{"id": "alternator", "out": &"alternator", "n": 1,
			"in": {&"motor": 1, &"electrical_component": 2},
			"tools": [&"screwdriver"], "station": 2, "t": 8.0},
	{"id": "splitter", "out": &"splitter", "n": 1,
			"in": {&"electrical_component": 2, &"wires": 4, &"resistor": 1}, "station": 2, "t": 5.0},
	{"id": "merger", "out": &"merger", "n": 1,
			"in": {&"wires": 4, &"diode": 1, &"electric_parts": 1}, "station": 2, "t": 5.0},
	{"id": "switch", "out": &"switch", "n": 1,
			"in": {&"electric_parts": 1, &"spring": 1, &"wires": 2}, "station": 2, "t": 4.0},
	{"id": "button", "out": &"button", "n": 1,
			"in": {&"electric_parts": 1, &"wires": 3, &"spring": 2}, "station": 2, "t": 4.0},
	{"id": "generator", "out": &"generator", "n": 1,
			"in": {&"fuel_can": 1, &"alternator": 1, &"wires": 4, &"assorted_metals": 1,
				&"screws": 6, &"gear": 2, &"small_engine": 1, &"pipe": 2, &"transformer": 1,
				&"scrap_sheet": 4}, "station": 2, "t": 20.0},
	{"id": "grinder", "out": &"grinder", "n": 1,
			"in": {&"gear": 8, &"motor": 1, &"scrap_sheet": 1, &"assorted_metals": 1,
				&"electric_parts": 1, &"transformer": 1, &"pipe": 4}, "station": 2, "t": 20.0},
]
