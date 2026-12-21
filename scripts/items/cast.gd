class_name HazoCast
extends RefCounted

const K := HazoItems.Kind
const C_CAST := HazoScrap.C_CAST

const REF_HARD := 35.0
const REF_TOUGH := 45.0
const REF_WEIGHT := 60.0

static func factors(key: String, seed: int) -> Dictionary:
	var t := HazoAlloys.traits(key, seed)
	if t.is_empty():
		return {"dmg": 1.0, "gather": 1.0, "dur": 1.0}
	var h := float(t["hardness"])
	var w := float(t["weight"])
	var tough := float(t["toughness"])
	return {
		"dmg": clampf(1.0 + (h - REF_HARD) / 100.0 + (w - REF_WEIGHT) / 200.0, 0.6, 1.8),
		"gather": clampf(1.0 + (h - REF_HARD) / 80.0, 0.5, 1.8),
		"dur": clampf(1.0 + (tough - REF_TOUGH) / 60.0 + (h - REF_HARD) / 200.0, 0.3, 2.5),
	}

static func of_slot(s: Dictionary, seed: int) -> Dictionary:
	return factors(str(s.get("m", "")), seed)

static func scaled(act: Dictionary, key: String, seed: int) -> Dictionary:
	if act.is_empty() or not HazoAlloys.is_key(key):
		return act
	var f := factors(key, seed)
	var out := act.duplicate(true)
	if out.has("dmg"):
		out["dmg"] = float(out["dmg"]) * float(f["dmg"])
	if out.has("gather"):
		var g: Dictionary = out["gather"]
		for k in g:
			g[k] = maxi(1, roundi(float(g[k]) * float(f["gather"])))
	return out

static func info_line(key: String, seed: int) -> String:
	var f := factors(key, seed)
	return "Hits x%.2f  ·  gathers x%.2f  ·  lasts x%.2f" % [f["dmg"], f["gather"], f["dur"]]

static func defs() -> Dictionary:
	var shaft := {"shape": "cyl", "r": 0.024, "h": 0.85, "color": HazoScrap.C_SCRAP}
	return {
		&"cast_workbench": {"name": "Cast Workbench", "kind": K.PLACEABLE, "stack": 1, "size": 0.6,
				"station": {"speed": 3.0, "tier": 3},
				"parts": [{"shape": "box", "size": Vector3(1.4, 0.1, 0.7), "at": Vector3(0, 0.4, 0), "color": C_CAST * 1.2},
					{"shape": "box", "size": Vector3(1.3, 0.8, 0.6), "at": Vector3(0, -0.05, 0), "color": C_CAST * 0.8},
					{"shape": "box", "size": Vector3(0.36, 0.06, 0.24), "at": Vector3(-0.4, 0.48, 0), "color": HazoStamping.C_DIE},
					{"shape": "cyl", "r": 0.06, "h": 0.12, "at": Vector3(0.45, 0.51, 0.1), "color": HazoScrap.C_COPPER}],
				"use": HazoItems._PLACE},
		&"cast_pickaxe": {"name": "Cast Pickaxe", "kind": K.TOOL, "stack": 1, "size": 0.9, "grip": 0.34,
				"parts": [shaft,
					{"shape": "blade", "r": 0.05, "h": 0.26, "at": Vector3(0.12, 0.4, 0), "rot": Vector3(0, 0, -95), "color": C_CAST * 1.2},
					{"shape": "blade", "r": 0.045, "h": 0.22, "at": Vector3(-0.1, 0.4, 0), "rot": Vector3(0, 0, 95), "color": C_CAST * 1.1},
					{"shape": "ring", "r": 0.03, "t": 0.012, "at": Vector3(0, 0.34, 0), "color": HazoScrap.C_ROPE}],
				"use": HazoItems._with_dig(HazoItems._head_tool(4, 16, 34.0, 0.9), "pick")},
		&"cast_shovel": {"name": "Cast Shovel", "kind": K.TOOL, "stack": 1, "size": 1.05, "grip": 0.4,
				"parts": [{"shape": "cyl", "r": 0.022, "h": 0.8, "at": Vector3(0, -0.1, 0), "color": HazoScrap.C_SCRAP},
					{"shape": "box", "size": Vector3(0.22, 0.27, 0.022), "at": Vector3(0, 0.45, 0), "color": C_CAST * 1.2},
					{"shape": "ring", "r": 0.03, "t": 0.012, "at": Vector3(0, 0.27, 0), "color": HazoScrap.C_ROPE}],
				"use": {"primary": {"act": "hit", "cd": 0.65, "reach": 2.5, "dig": "shovel",
						"gather": {"bush": 1}, "dmg": 15.0, "build": 3.0}}},
		&"cast_dagger": {"name": "Cast Dagger", "kind": K.WEAPON, "stack": 1, "size": 0.38, "grip": 0.06,
				"class": "technical", "block": 0.45,
				"parts": [{"shape": "cyl", "r": 0.016, "h": 0.12, "color": HazoScrap.C_SCRAP},
					{"shape": "box", "size": Vector3(0.08, 0.016, 0.02), "at": Vector3(0, 0.065, 0), "color": C_CAST},
					{"shape": "blade", "r": 0.03, "h": 0.24, "at": Vector3(0, 0.19, 0), "color": C_CAST * 1.3}],
				"use": {"primary": {"act": "swipe", "cd": 0.33, "reach": 1.9, "dmg": 16.0, "st": 3.0,
						"wound": "cut", "gather": {"bush": 2}, "build": 1.0},
					"secondary": {"act": "jab", "cd": 0.52, "reach": 2.0, "dmg": 26.0, "st": 4.0,
						"wound": "deep", "knock": 2.5, "gather": {"bush": 1}, "build": 1.0}}},
		&"cast_knife": {"name": "Cast Knife", "kind": K.WEAPON, "stack": 1, "size": 0.3, "grip": 0.05,
				"class": "technical", "block": 0.3,
				"parts": [{"shape": "cyl", "r": 0.016, "h": 0.13, "color": HazoItems.C_WOOD},
					{"shape": "ring", "r": 0.02, "t": 0.008, "at": Vector3(0, 0.05, 0), "color": HazoItems.C_STRING},
					{"shape": "blade", "r": 0.024, "h": 0.15, "at": Vector3(0, 0.14, 0), "color": C_CAST * 1.3}],
				"use": {"primary": {"act": "swipe", "cd": 0.4, "reach": 2.0, "dmg": 18.0, "st": 3.0,
						"wound": "cut", "gather": {"bush": 3}, "build": 1.0},
					"secondary": {"act": "jab", "cd": 0.7, "reach": 2.2, "dmg": 28.0, "st": 4.0,
						"wound": "deep", "gather": {"bush": 1}, "build": 1.0}}},
	}

const DESC := {
	&"cast_workbench": "A cast-iron bench. Casts tools from any metal, and makes what the Scrap Workbench does, faster.",
	&"cast_pickaxe": "A cast pick. Breaks rock best. Its metal decides how well.",
	&"cast_shovel": "A cast shovel. Digs soil fast.",
	&"cast_dagger": "A cast dagger: quick cuts and a hard jab.",
	&"cast_knife": "A cast knife. Swipe, or jab hard.",
}

const _ANY := &"ingot:*"
const RECIPES := [
	{"id": "cast_workbench", "out": &"cast_workbench", "n": 1,
			"in": {&"ingot:iron6": 12, &"ingot:copper5tin1": 8, &"screws": 8},
			"tools": [&"hammer", &"screwdriver"], "station": 2, "t": 20.0},
	{"id": "cast_axe_cwb", "out": &"cast_axe", "n": 1, "in": {_ANY: 2, &"pipe": 2, &"rope": 1},
			"tools": [&"hammer"], "station": 3, "t": 8.0, "metal_out": _ANY},
	{"id": "cast_pickaxe_cwb", "out": &"cast_pickaxe", "n": 1, "in": {_ANY: 2, &"pipe": 2, &"rope": 1},
			"tools": [&"hammer"], "station": 3, "t": 8.0, "metal_out": _ANY},
	{"id": "cast_shovel_cwb", "out": &"cast_shovel", "n": 1, "in": {_ANY: 2, &"pipe": 2},
			"tools": [&"hammer"], "station": 3, "t": 7.0, "metal_out": _ANY},
	{"id": "cast_sword_cwb", "out": &"cast_sword", "n": 1, "in": {_ANY: 3, &"pipe": 1, &"rope": 1},
			"tools": [&"hammer", &"filer"], "station": 3, "t": 9.0, "metal_out": _ANY},
	{"id": "cast_dagger_cwb", "out": &"cast_dagger", "n": 1, "in": {_ANY: 1, &"rope": 1},
			"tools": [&"hammer", &"filer"], "station": 3, "t": 5.0, "metal_out": _ANY},
	{"id": "cast_knife_cwb", "out": &"cast_knife", "n": 1, "in": {_ANY: 1, &"stick": 1},
			"tools": [&"hammer", &"filer"], "station": 3, "t": 4.0, "metal_out": _ANY},
	{"id": "cast_spear_cwb", "out": &"cast_spear", "n": 1, "in": {_ANY: 1, &"pipe": 4, &"rope": 1},
			"tools": [&"hammer"], "station": 3, "t": 7.0, "metal_out": _ANY},
	{"id": "cast_hammer_cwb", "out": &"cast_hammer", "n": 1, "in": {_ANY: 3, &"pipe": 1},
			"tools": [&"hammer"], "station": 3, "t": 6.0, "metal_out": _ANY},
	{"id": "cast_sledgehammer_cwb", "out": &"cast_sledgehammer", "n": 1, "in": {_ANY: 6, &"pipe": 4, &"rope": 2},
			"tools": [&"hammer"], "station": 3, "t": 10.0, "metal_out": _ANY},
	{"id": "cast_anvil_cwb", "out": &"cast_anvil", "n": 1, "in": {_ANY: 8},
			"tools": [&"hammer"], "station": 3, "t": 12.0, "metal_out": _ANY},
	{"id": "cast_axe_stamped", "out": &"cast_axe", "n": 1,
			"in": {&"stamped_axe_head:*": 1, &"shaft": 1, &"string": 2}, "t": 4.0,
			"metal_out": &"stamped_axe_head:*"},
	{"id": "cast_pickaxe_stamped", "out": &"cast_pickaxe", "n": 1,
			"in": {&"stamped_pickaxe_head:*": 1, &"shaft": 1, &"string": 2}, "t": 4.0,
			"metal_out": &"stamped_pickaxe_head:*"},
	{"id": "cast_knife_stamped", "out": &"cast_knife", "n": 1,
			"in": {&"stamped_knife_blade:*": 1, &"stick": 1, &"string": 1}, "t": 3.0,
			"metal_out": &"stamped_knife_blade:*"},
	{"id": "cast_spear_stamped", "out": &"cast_spear", "n": 1,
			"in": {&"stamped_spearhead:*": 1, &"pole": 1, &"string": 2}, "t": 4.0,
			"metal_out": &"stamped_spearhead:*"},
]
