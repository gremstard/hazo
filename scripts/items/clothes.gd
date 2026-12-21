class_name HazoClothes
extends RefCounted

const K := HazoItems.Kind

const C_RED := Color(0.72, 0.16, 0.14)
const C_WHITE := Color(0.88, 0.88, 0.86)
const C_NAVY := Color(0.16, 0.22, 0.36)
const C_LEATHER := Color(0.42, 0.27, 0.15)
const C_OLIVE := Color(0.34, 0.38, 0.22)
const C_KHAKI := Color(0.62, 0.56, 0.40)
const C_PRESS := Color(0.30, 0.44, 0.62)
const C_BLACK := Color(0.12, 0.12, 0.13)
const C_GLASS := Color(0.12, 0.20, 0.16)

static func _wearable(name: String, wear: String, layer: String, size: float, parts: Array,
		extra := {}) -> Dictionary:
	var d := {"name": name, "kind": K.WEARABLE, "stack": 1, "size": size, "wear": wear,
			"layer": layer, "rarity": 2, "parts": parts}
	d.merge(extra, true)
	return d

static func defs() -> Dictionary:
	return {
		&"fingerless_gloves": _wearable("Fingerless Gloves", "hands", "mid", 0.2, _gloves(C_BLACK, false),
				{"armor": 0.02}),
		&"racing_suit": _wearable("Racing Suit", "body", "mid", 0.6,
				_suit(C_RED, C_WHITE), {"armor": 0.05, "bag": 2}),
		&"mechanic_suit": _wearable("Mechanic Suit", "body", "mid", 0.6,
				_suit(C_NAVY, C_NAVY * 0.8), {"armor": 0.03, "bag": 4}),
		&"racing_helmet": _wearable("Racing Helmet", "head", "armour", 0.3,
				[{"shape": "ball", "r": 0.13, "color": C_RED},
					{"shape": "box", "size": Vector3(0.16, 0.06, 0.04), "at": Vector3(0, 0.0, 0.11), "color": C_BLACK},
					{"shape": "ring", "r": 0.13, "t": 0.015, "at": Vector3(0, -0.06, 0), "color": C_WHITE}],
				{"armor": 0.12, "dur": 300.0, "rarity": 3}),
		&"welding_mask": _wearable("Welding Mask", "visor", "outer", 0.3,
				[{"shape": "box", "size": Vector3(0.22, 0.24, 0.05), "color": C_BLACK * 1.4},
					{"shape": "box", "size": Vector3(0.12, 0.05, 0.01), "at": Vector3(0, 0.03, 0.03), "color": C_GLASS, "emit": 0.15},
					{"shape": "ring", "r": 0.11, "t": 0.012, "at": Vector3(0, 0.0, -0.06), "rot": Vector3(90, 0, 0), "color": C_BLACK}],
				{"armor": 0.06}),
		&"metalworking_apron": _wearable("Metalworking Apron", "body", "outer", 0.55,
				[{"shape": "box", "size": Vector3(0.36, 0.56, 0.03), "color": C_LEATHER},
					{"shape": "box", "size": Vector3(0.2, 0.1, 0.035), "at": Vector3(0, -0.12, 0.005), "color": C_LEATHER * 0.8},
					{"shape": "box", "size": Vector3(0.02, 0.2, 0.02), "at": Vector3(0.1, 0.36, 0), "color": C_LEATHER * 0.7},
					{"shape": "box", "size": Vector3(0.02, 0.2, 0.02), "at": Vector3(-0.1, 0.36, 0), "color": C_LEATHER * 0.7}],
				{"armor": 0.08, "bag": 2}),
		&"smithing_gloves": _wearable("Smithing Gloves", "hands", "outer", 0.24, _gloves(C_LEATHER, true),
				{"armor": 0.05}),
		&"military_vest": _wearable("Military Vest", "belt", "outer", 0.5,
				[{"shape": "box", "size": Vector3(0.38, 0.4, 0.09), "color": C_OLIVE},
					{"shape": "box", "size": Vector3(0.09, 0.11, 0.05), "at": Vector3(-0.1, -0.08, 0.06), "color": C_OLIVE * 0.8},
					{"shape": "box", "size": Vector3(0.09, 0.11, 0.05), "at": Vector3(0.0, -0.08, 0.06), "color": C_OLIVE * 0.8},
					{"shape": "box", "size": Vector3(0.09, 0.11, 0.05), "at": Vector3(0.1, -0.08, 0.06), "color": C_OLIVE * 0.8},
					{"shape": "box", "size": Vector3(0.4, 0.04, 0.1), "at": Vector3(0, -0.2, 0), "color": C_BLACK}],
				{"armor": 0.08, "hotbar": 3}),
		&"war_helmet": _wearable("War Helmet", "head", "armour", 0.3,
				[{"shape": "ball", "r": 0.14, "at": Vector3(0, 0.02, 0), "color": C_OLIVE * 0.9},
					{"shape": "cyl", "r": 0.16, "h": 0.015, "at": Vector3(0, -0.04, 0), "color": C_OLIVE * 0.75},
					{"shape": "box", "size": Vector3(0.02, 0.06, 0.24), "at": Vector3(0, -0.09, 0), "color": C_BLACK}],
				{"armor": 0.2, "dur": 340.0, "rarity": 3}),
		&"press_vest": _wearable("Press Vest", "body", "armour", 0.55,
				[{"shape": "box", "size": Vector3(0.4, 0.48, 0.1), "color": C_PRESS},
					{"shape": "box", "size": Vector3(0.24, 0.07, 0.01), "at": Vector3(0, 0.08, 0.055), "color": C_WHITE},
					{"shape": "box", "size": Vector3(0.42, 0.03, 0.11), "at": Vector3(0, -0.18, 0), "color": C_PRESS * 0.7}],
				{"armor": 0.3, "dur": 320.0, "rarity": 3}),
		&"police_hat": _wearable("Police Hat", "head", "outer", 0.26,
				[{"shape": "cyl", "r": 0.12, "r2": 0.13, "h": 0.09, "color": C_NAVY * 0.8},
					{"shape": "cyl", "r": 0.13, "h": 0.012, "at": Vector3(0.0, -0.045, 0.05), "color": C_BLACK},
					{"shape": "box", "size": Vector3(0.04, 0.04, 0.01), "at": Vector3(0, 0.01, 0.12), "color": Color(0.85, 0.7, 0.3)}],
				{"armor": 0.03}),
		&"cargo_pants": _wearable("Cargo Pants", "legs", "mid", 0.6,
				[{"shape": "box", "size": Vector3(0.14, 0.6, 0.14), "at": Vector3(-0.08, 0, 0), "color": C_KHAKI},
					{"shape": "box", "size": Vector3(0.14, 0.6, 0.14), "at": Vector3(0.08, 0, 0), "color": C_KHAKI},
					{"shape": "box", "size": Vector3(0.06, 0.1, 0.04), "at": Vector3(-0.15, -0.05, 0.0), "color": C_KHAKI * 0.85},
					{"shape": "box", "size": Vector3(0.06, 0.1, 0.04), "at": Vector3(0.15, -0.05, 0.0), "color": C_KHAKI * 0.85}],
				{"bag": 6}),
	}

static func _gloves(col: Color, cuffs: bool) -> Array:
	var out := []
	for side in [-1.0, 1.0]:
		out.append({"shape": "box", "size": Vector3(0.08, 0.1, 0.035), "at": Vector3(side * 0.06, 0, 0), "color": col})
		if cuffs:
			out.append({"shape": "cyl", "r": 0.05, "h": 0.07, "at": Vector3(side * 0.06, -0.08, 0), "color": col * 0.85})
		else:
			out.append({"shape": "box", "size": Vector3(0.07, 0.03, 0.03), "at": Vector3(side * 0.06, 0.065, 0),
					"color": Color(0.85, 0.66, 0.52)})
	return out

static func _suit(col: Color, trim: Color) -> Array:
	return [{"shape": "box", "size": Vector3(0.36, 0.4, 0.12), "at": Vector3(0, 0.25, 0), "color": col},
		{"shape": "box", "size": Vector3(0.15, 0.5, 0.12), "at": Vector3(-0.09, -0.2, 0), "color": col},
		{"shape": "box", "size": Vector3(0.15, 0.5, 0.12), "at": Vector3(0.09, -0.2, 0), "color": col},
		{"shape": "box", "size": Vector3(0.04, 0.4, 0.125), "at": Vector3(0, 0.25, 0), "color": trim}]

const DESC := {
	&"fingerless_gloves": "Leather gloves with the fingers cut off. They look the part.",
	&"racing_suit": "A fireproof racing suit with a couple of pockets.",
	&"mechanic_suit": "Overalls with pockets everywhere.",
	&"racing_helmet": "A full-face racing helmet. Takes a hit to the head.",
	&"welding_mask": "A welder's mask with a dark glass window.",
	&"metalworking_apron": "A heavy leather apron for the forge, with a pocket.",
	&"smithing_gloves": "Thick leather gauntlets for the forge.",
	&"military_vest": "A load-bearing vest with pouches on the belt: three more hotbar slots.",
	&"war_helmet": "A steel army helmet.",
	&"press_vest": "A blue armoured vest marked PRESS. Stops a good share of a hit.",
	&"police_hat": "A peaked police cap.",
	&"cargo_pants": "Trousers with big side pockets.",
}
