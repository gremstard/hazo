class_name HazoItems
extends RefCounted

enum Kind { RESOURCE, TOOL, WEAPON, USABLE, PLACEABLE, WEARABLE }

const LOAF := "res://assets/packs/loafbrr_assets/"
const NATURE := "res://assets/Ultimate Nature Pack by Quaternius/OBJ/"

const C_WOOD := Color(0.56, 0.39, 0.23)
const C_WOOD_DARK := Color(0.40, 0.27, 0.16)
const C_WOOD_LIGHT := Color(0.72, 0.56, 0.36)
const C_STONE := Color(0.58, 0.58, 0.60)
const C_STONE_DARK := Color(0.44, 0.44, 0.47)
const C_STRING := Color(0.86, 0.80, 0.58)
const C_FIBER := Color(0.86, 0.76, 0.36)
const C_QUARTZ := Color(1.0, 0.70, 0.86)
const C_PYRITE := Color(0.70, 0.46, 0.03)

const C_DIRT := Color(0.42, 0.30, 0.19)
const C_SAND := Color(0.80, 0.73, 0.52)
const C_TERRACOTTA := Color(0.72, 0.40, 0.26)
const C_FLINT := Color(0.20, 0.20, 0.23)
const C_CLAY := Color(0.66, 0.46, 0.34)
const C_ADOBE := Color(0.70, 0.55, 0.38)
const C_WATER := Color(0.30, 0.55, 0.85)
const C_SEAWATER := Color(0.22, 0.55, 0.55)
const C_HIDE := Color(0.55, 0.38, 0.24)
const C_BONE := Color(0.88, 0.85, 0.74)
const C_TOOTH := Color(0.95, 0.94, 0.88)
const C_MEAT := Color(0.70, 0.18, 0.18)
const C_FAT := Color(0.95, 0.88, 0.82)
const C_WOOL := Color(0.93, 0.91, 0.84)
const C_FUR := Color(0.45, 0.42, 0.40)
const C_OIL := Color(0.85, 0.72, 0.30)
const C_SCALE := Color(0.62, 0.72, 0.78)
const C_FISH := Color(0.94, 0.62, 0.55)

const _PLACE := {"primary": {"act": "place", "cd": 0.3}, "secondary": {"act": "rotate", "cd": 0.2}}
const _BOWL_PARTS := [{"shape": "cyl", "r": 0.09, "h": 0.05, "color": C_CLAY},
	{"shape": "cyl", "r": 0.075, "h": 0.01, "at": Vector3(0, 0.022, 0), "color": C_CLAY * 0.8}]
const _CUP_PARTS := [{"shape": "cyl", "r": 0.045, "h": 0.1, "color": C_CLAY},
	{"shape": "cyl", "r": 0.036, "h": 0.01, "at": Vector3(0, 0.046, 0), "color": C_CLAY * 0.75}]
const PITCHER_UNITS := 3

const RENAMED := {
	&"wood_foundation": &"fiber_foundation", &"wood_wall": &"fiber_wall",
	&"wood_ceiling": &"fiber_ceiling",
}

const _ROCK_HIT := {"act": "hit", "cd": 0.9, "reach": 2.3,
		"gather": {"wood": 2, "stone": 2, "bush": 1}, "dmg": 8.0, "build": 3.0}
static func _head_tool(wood: int, stone: int, dmg: float, cd: float) -> Dictionary:
	return {
		"primary": {"act": "hit", "cd": cd, "reach": 2.5,
				"gather": {"wood": wood, "stone": stone, "bush": 2}, "dmg": dmg * 0.6,
				"build": dmg * 0.5},
		"secondary": {"act": "swing", "cd": cd * 1.25, "reach": 2.6,
				"gather": {"wood": maxi(1, wood / 3), "stone": maxi(1, stone / 3), "bush": 2},
				"dmg": dmg, "build": dmg * 0.3},
	}

static func _with_dig(use: Dictionary, dig: String) -> Dictionary:
	use["primary"]["dig"] = dig
	return use

static var DEFS := {
	&"rock": {"name": "Rock", "kind": Kind.TOOL, "stack": 1,
			"model": NATURE + "Rock_1.obj", "size": 0.34, "tint": Color(1, 1, 1),
			"use": {"primary": _ROCK_HIT}},
	&"pebble": {"name": "Pebble", "kind": Kind.RESOURCE, "stack": 64,
			"model": NATURE + "Rock_3.obj", "size": 0.12, "tint": Color(1.05, 1.05, 1.05)},
	&"twig": {"name": "Twig", "kind": Kind.RESOURCE, "stack": 64,
			"model": LOAF + "Hilly_Prop_Branch_3.obj", "size": 0.32, "tint": Color(1.1, 1.05, 1.0)},
	&"branch": {"name": "Branch", "kind": Kind.RESOURCE, "stack": 16,
			"model": LOAF + "Hilly_Prop_Branch_1.obj", "size": 1.3, "tint": Color(1, 1, 1)},
	&"yellow_grass": {"name": "Fiber", "kind": Kind.RESOURCE, "stack": 1,
			"model": NATURE + "Grass.obj", "size": 1.3, "recolor": Color(0.96, 0.84, 0.26)},

	&"wood": {"name": "Wood", "kind": Kind.RESOURCE, "stack": 100, "size": 0.45,
			"parts": [{"shape": "cyl", "r": 0.085, "h": 0.45, "rot": Vector3(0, 0, 90), "color": C_WOOD},
				{"shape": "cyl", "r": 0.06, "h": 0.40, "at": Vector3(0, 0.1, 0.09),
				"rot": Vector3(0, 0, 90), "color": C_WOOD_LIGHT}]},
	&"stone": {"name": "Stone", "kind": Kind.RESOURCE, "stack": 100,
			"model": NATURE + "Rock_2.obj", "size": 0.24, "tint": Color(0.9, 0.9, 0.92)},
	&"fiber": {"name": "Fiber", "kind": Kind.RESOURCE, "stack": 100, "size": 0.4,
			"parts": [{"shape": "box", "size": Vector3(0.02, 0.4, 0.02), "rot": Vector3(0, 0, 8), "color": C_FIBER},
				{"shape": "box", "size": Vector3(0.02, 0.38, 0.02), "at": Vector3(0.03, 0, 0.01), "rot": Vector3(0, 0, -6), "color": C_FIBER * 0.9},
				{"shape": "box", "size": Vector3(0.02, 0.36, 0.02), "at": Vector3(-0.025, 0, 0.02), "rot": Vector3(4, 0, 2), "color": C_FIBER * 1.08},
				{"shape": "box", "size": Vector3(0.08, 0.03, 0.05), "at": Vector3(0, -0.04, 0.01), "color": C_STRING * 0.8}]},
	&"berries": {"name": "Berries", "kind": Kind.USABLE, "stack": 32, "size": 0.1,
			"parts": [{"shape": "ball", "r": 0.025, "color": Color(0.55, 0.10, 0.28)},
				{"shape": "ball", "r": 0.024, "at": Vector3(0.04, 0, 0.01), "color": Color(0.45, 0.08, 0.30)},
				{"shape": "ball", "r": 0.023, "at": Vector3(0.02, 0.035, -0.01), "color": Color(0.62, 0.14, 0.26)},
				{"shape": "ball", "r": 0.022, "at": Vector3(-0.03, 0.01, 0.03), "color": Color(0.50, 0.09, 0.33)}],
			"use": {"primary": {"act": "eat", "cd": 0.8, "food": 6.0, "water": 2.0, "hp": 3.0}}},
	&"bramble": {"name": "Bramble", "kind": Kind.RESOURCE, "stack": 64,
			"model": LOAF + "Hilly_Prop_Branch_2.obj", "size": 0.45, "tint": Color(0.75, 0.95, 0.55)},
	&"quartz_shard": {"name": "Quartz Shard", "kind": Kind.RESOURCE, "stack": 64, "size": 0.16,
			"parts": [{"shape": "crystal", "r": 0.03, "h": 0.15, "rot": Vector3(0, 0, 12), "color": C_QUARTZ, "emit": 0.7},
				{"shape": "crystal", "r": 0.022, "h": 0.1, "at": Vector3(0.04, -0.02, 0.01), "rot": Vector3(10, 0, -25), "color": C_QUARTZ, "emit": 0.7},
				{"shape": "crystal", "r": 0.018, "h": 0.08, "at": Vector3(-0.035, -0.03, 0.02), "rot": Vector3(-15, 0, 30), "color": C_QUARTZ, "emit": 0.7}]},
	&"pyrite_nugget": {"name": "Pyrite Nugget", "kind": Kind.RESOURCE, "stack": 64, "size": 0.14,
			"parts": [{"shape": "box", "size": Vector3(0.07, 0.07, 0.07), "rot": Vector3(10, 20, 0), "color": C_PYRITE, "emit": 0.15},
				{"shape": "box", "size": Vector3(0.05, 0.05, 0.05), "at": Vector3(0.05, -0.01, 0.02), "rot": Vector3(-5, 45, 10), "color": C_PYRITE, "emit": 0.15},
				{"shape": "box", "size": Vector3(0.04, 0.04, 0.04), "at": Vector3(-0.04, -0.015, 0.03), "rot": Vector3(30, 10, 0), "color": C_PYRITE * 0.9, "emit": 0.15}]},

	&"cobble": {"name": "Cobble", "kind": Kind.RESOURCE, "stack": 100, "size": 0.16,
			"parts": [{"shape": "box", "size": Vector3(0.16, 0.09, 0.12), "rot": Vector3(0, 12, 0), "color": C_STONE}]},
	&"string": {"name": "String", "kind": Kind.RESOURCE, "stack": 64, "size": 0.16,
			"parts": [{"shape": "ring", "r": 0.06, "t": 0.014, "color": C_STRING},
				{"shape": "ring", "r": 0.05, "t": 0.014, "at": Vector3(0, 0.02, 0), "color": C_STRING * 0.92}]},
	&"weave_patch": {"name": "Weave Patch", "kind": Kind.RESOURCE, "stack": 32, "size": 0.3,
			"parts": [{"shape": "box", "size": Vector3(0.3, 0.025, 0.3), "color": C_FIBER * 0.85},
				{"shape": "box", "size": Vector3(0.3, 0.03, 0.03), "at": Vector3(0, 0.003, 0.06), "color": C_FIBER * 0.7},
				{"shape": "box", "size": Vector3(0.03, 0.03, 0.3), "at": Vector3(-0.06, 0.003, 0), "color": C_FIBER * 0.7}]},
	&"large_weave": {"name": "Large Weave", "kind": Kind.RESOURCE, "stack": 8, "size": 0.65,
			"parts": [{"shape": "box", "size": Vector3(0.65, 0.04, 0.65), "color": C_FIBER * 0.75},
				{"shape": "box", "size": Vector3(0.65, 0.045, 0.05), "at": Vector3(0, 0.002, 0.15), "color": C_FIBER * 0.6},
				{"shape": "box", "size": Vector3(0.65, 0.045, 0.05), "at": Vector3(0, 0.002, -0.15), "color": C_FIBER * 0.6},
				{"shape": "box", "size": Vector3(0.05, 0.045, 0.65), "at": Vector3(0.15, 0.002, 0), "color": C_FIBER * 0.6},
				{"shape": "box", "size": Vector3(0.05, 0.045, 0.65), "at": Vector3(-0.15, 0.002, 0), "color": C_FIBER * 0.6}]},
	&"stick": {"name": "Stick", "kind": Kind.RESOURCE, "stack": 64, "size": 0.5,
			"parts": [{"shape": "cyl", "r": 0.016, "h": 0.5, "rot": Vector3(0, 0, 4), "color": C_WOOD}]},
	&"shaft": {"name": "Shaft", "kind": Kind.RESOURCE, "stack": 32, "size": 0.8,
			"parts": [{"shape": "cyl", "r": 0.022, "h": 0.8, "color": C_WOOD_LIGHT}]},
	&"pole": {"name": "Pole", "kind": Kind.RESOURCE, "stack": 16, "size": 1.8,
			"parts": [{"shape": "cyl", "r": 0.04, "h": 1.8, "color": C_WOOD}]},
	&"sharpened_cobble": {"name": "Sharpened Cobble", "kind": Kind.RESOURCE, "stack": 32, "size": 0.17,
			"parts": [{"shape": "blade", "r": 0.06, "h": 0.17, "rot": Vector3(0, 0, 90), "color": C_STONE}]},
	&"sharpened_pebble": {"name": "Sharpened Pebble", "kind": Kind.RESOURCE, "stack": 32, "size": 0.1,
			"parts": [{"shape": "blade", "r": 0.03, "h": 0.1, "rot": Vector3(0, 0, 90), "color": C_STONE * 1.08}]},
	&"flattened_cobble": {"name": "Flattened Cobble", "kind": Kind.RESOURCE, "stack": 32, "size": 0.17,
			"parts": [{"shape": "box", "size": Vector3(0.17, 0.035, 0.12), "color": C_STONE_DARK}]},

	&"dirt": {"name": "Dirt", "kind": Kind.RESOURCE, "stack": 100, "size": 0.2,
			"parts": [{"shape": "ball", "r": 0.09, "color": C_DIRT},
				{"shape": "ball", "r": 0.06, "at": Vector3(0.07, -0.02, 0.02), "color": C_DIRT * 0.9}]},
	&"sand": {"name": "Sand", "kind": Kind.RESOURCE, "stack": 100, "size": 0.2,
			"parts": [{"shape": "ball", "r": 0.09, "color": C_SAND},
				{"shape": "ball", "r": 0.06, "at": Vector3(-0.06, -0.02, 0.03), "color": C_SAND * 0.94}]},
	&"terracotta": {"name": "Terracotta", "kind": Kind.RESOURCE, "stack": 100, "size": 0.18,
			"parts": [{"shape": "box", "size": Vector3(0.16, 0.08, 0.12), "rot": Vector3(0, 20, 0), "color": C_TERRACOTTA}]},
	&"flint": {"name": "Flint", "kind": Kind.RESOURCE, "stack": 64, "size": 0.12,
			"parts": [{"shape": "blade", "r": 0.04, "h": 0.11, "rot": Vector3(0, 0, 70), "color": C_FLINT}]},
	&"clay": {"name": "Clay", "kind": Kind.RESOURCE, "stack": 64, "size": 0.16,
			"parts": [{"shape": "ball", "r": 0.075, "color": C_CLAY},
				{"shape": "box", "size": Vector3(0.12, 0.05, 0.1), "at": Vector3(0, -0.04, 0), "color": C_CLAY * 0.95}]},
	&"water": {"name": "Water", "kind": Kind.RESOURCE, "stack": 1, "size": 0.14,
			"parts": [{"shape": "ball", "r": 0.06, "color": C_WATER, "emit": 0.2}]},
	&"fresh_water": {"name": "Fresh Water", "kind": Kind.RESOURCE, "stack": 1, "size": 0.14,
			"parts": [{"shape": "ball", "r": 0.06, "color": C_WATER * 1.1, "emit": 0.3}]},

	&"bowl": {"name": "Bowl", "kind": Kind.RESOURCE, "stack": 8, "size": 0.2,
			"parts": _BOWL_PARTS},
	&"bowl_of_berries": {"name": "Bowl of Berries", "kind": Kind.USABLE, "stack": 4, "size": 0.2,
			"parts": _BOWL_PARTS + [{"shape": "ball", "r": 0.06, "at": Vector3(0, 0.03, 0), "color": Color(0.55, 0.10, 0.28)}],
			"use": {"primary": {"act": "eat", "cd": 1.2, "food": 45.0, "water": 12.0, "hp": 20.0,
					"returns": &"bowl"}}},
	&"cup": {"name": "Cup", "kind": Kind.RESOURCE, "stack": 8, "size": 0.12,
			"parts": _CUP_PARTS},
	&"cup_of_water": {"name": "Cup of Water", "kind": Kind.USABLE, "stack": 4, "size": 0.12,
			"parts": _CUP_PARTS + [{"shape": "cyl", "r": 0.036, "h": 0.01, "at": Vector3(0, 0.035, 0), "color": C_WATER}],
			"use": {"primary": {"act": "drink", "cd": 1.0, "water": 20.0, "returns": &"cup"}}},
	&"berry_juice": {"name": "Berry Juice", "kind": Kind.USABLE, "stack": 4, "size": 0.12,
			"parts": _CUP_PARTS + [{"shape": "cyl", "r": 0.036, "h": 0.01, "at": Vector3(0, 0.035, 0), "color": Color(0.5, 0.08, 0.25)}],
			"use": {"primary": {"act": "drink", "cd": 1.0, "water": 28.0, "food": 8.0, "hp": 5.0,
					"returns": &"cup"}}},

	&"hammer": {"name": "Hammer", "kind": Kind.TOOL, "stack": 1, "size": 0.62, "grip": 0.25,
			"parts": [{"shape": "cyl", "r": 0.022, "h": 0.55, "color": C_WOOD_LIGHT},
				{"shape": "cyl", "r": 0.06, "h": 0.2, "at": Vector3(0, 0.29, 0), "rot": Vector3(0, 0, 90), "color": C_WOOD_DARK}],
			"use": {"primary": {"act": "hit", "cd": 0.8, "reach": 2.4,
					"gather": {"wood": 2, "stone": 3, "bush": 1}, "dmg": 10.0, "build": 6.0},
				"secondary": {"act": "hit", "cd": 1.4, "reach": 2.4,
					"gather": {"wood": 3, "stone": 5, "bush": 1}, "dmg": 18.0, "build": 12.0}}},
	&"sharpener": {"name": "Sharpener", "kind": Kind.TOOL, "stack": 1, "size": 0.2,
			"parts": [{"shape": "box", "size": Vector3(0.2, 0.035, 0.06), "color": C_QUARTZ, "emit": 0.35}]},
	&"large_hammer": {"name": "Large Hammer", "kind": Kind.TOOL, "stack": 1, "size": 0.85, "grip": 0.32,
			"parts": [{"shape": "cyl", "r": 0.024, "h": 0.8, "color": C_WOOD_LIGHT},
				{"shape": "box", "size": Vector3(0.2, 0.09, 0.11), "at": Vector3(0, 0.4, 0), "color": C_STONE_DARK},
				{"shape": "ring", "r": 0.03, "t": 0.012, "at": Vector3(0, 0.33, 0), "color": C_STRING}],
			"use": _head_tool(3, 6, 26.0, 1.05)},
	&"crude_pick": {"name": "Crude Pick", "kind": Kind.TOOL, "stack": 1, "size": 0.85, "grip": 0.32,
			"parts": [{"shape": "cyl", "r": 0.024, "h": 0.8, "color": C_WOOD_LIGHT},
				{"shape": "blade", "r": 0.05, "h": 0.2, "at": Vector3(0.1, 0.4, 0), "rot": Vector3(0, 0, -90), "color": C_STONE},
				{"shape": "ring", "r": 0.03, "t": 0.012, "at": Vector3(0, 0.36, 0), "color": C_STRING}],
			"use": _with_dig(_head_tool(2, 8, 20.0, 1.0), "pick")},
	&"doublehammer": {"name": "Doublehammer", "kind": Kind.TOOL, "stack": 1, "size": 0.85, "grip": 0.32,
			"parts": [{"shape": "cyl", "r": 0.024, "h": 0.8, "color": C_WOOD_LIGHT},
				{"shape": "box", "size": Vector3(0.3, 0.1, 0.12), "at": Vector3(0, 0.4, 0), "color": C_STONE_DARK},
				{"shape": "box", "size": Vector3(0.05, 0.12, 0.13), "at": Vector3(0, 0.4, 0), "color": C_STRING},],
			"use": _head_tool(3, 10, 32.0, 1.3)},
	&"cutter_axe": {"name": "Cutter Axe", "kind": Kind.TOOL, "stack": 1, "size": 0.85, "grip": 0.32,
			"parts": [{"shape": "cyl", "r": 0.024, "h": 0.8, "color": C_WOOD_LIGHT},
				{"shape": "blade", "r": 0.06, "h": 0.15, "at": Vector3(0.08, 0.38, 0), "rot": Vector3(0, 0, -90), "color": C_STONE},
				{"shape": "blade", "r": 0.06, "h": 0.15, "at": Vector3(-0.08, 0.38, 0), "rot": Vector3(0, 0, 90), "color": C_STONE},
				{"shape": "ring", "r": 0.03, "t": 0.012, "at": Vector3(0, 0.34, 0), "color": C_STRING}],
			"use": _head_tool(9, 2, 24.0, 1.05)},
	&"crude_axe": {"name": "Crude Axe", "kind": Kind.TOOL, "stack": 1, "size": 0.85, "grip": 0.32,
			"parts": [{"shape": "cyl", "r": 0.024, "h": 0.8, "color": C_WOOD_LIGHT},
				{"shape": "blade", "r": 0.06, "h": 0.16, "at": Vector3(0.08, 0.38, 0), "rot": Vector3(0, 0, -90), "color": C_STONE},
				{"shape": "box", "size": Vector3(0.1, 0.07, 0.1), "at": Vector3(-0.06, 0.38, 0), "color": C_STONE_DARK},
				{"shape": "ring", "r": 0.03, "t": 0.012, "at": Vector3(0, 0.34, 0), "color": C_STRING}],
			"use": _head_tool(7, 4, 22.0, 1.0)},
	&"mini_pick": {"name": "Mini Pick", "kind": Kind.TOOL, "stack": 1, "size": 0.45, "grip": 0.15,
			"parts": [{"shape": "cyl", "r": 0.016, "h": 0.4, "color": C_WOOD},
				{"shape": "blade", "r": 0.028, "h": 0.1, "at": Vector3(0.05, 0.2, 0), "rot": Vector3(0, 0, -90), "color": C_STONE},
				{"shape": "ring", "r": 0.02, "t": 0.008, "at": Vector3(0, 0.18, 0), "color": C_STRING}],
			"use": {"primary": {"act": "hit", "cd": 0.45, "reach": 2.2, "dig": "mini_pick",
					"gather": {"wood": 1, "stone": 3, "bush": 1}, "dmg": 9.0, "build": 3.0}}},

	&"crude_hoe": {"name": "Crude Hoe", "kind": Kind.TOOL, "stack": 1, "size": 0.9, "grip": 0.34,
			"parts": [{"shape": "cyl", "r": 0.022, "h": 0.85, "color": C_WOOD_LIGHT},
				{"shape": "box", "size": Vector3(0.2, 0.025, 0.11), "at": Vector3(0.09, 0.42, 0), "rot": Vector3(0, 0, -12), "color": C_STONE},
				{"shape": "ring", "r": 0.03, "t": 0.012, "at": Vector3(0, 0.38, 0), "color": C_STRING}],
			"use": {"primary": {"act": "hit", "cd": 0.85, "reach": 2.5, "dig": "hoe",
					"gather": {"bush": 1}, "dmg": 7.0, "build": 2.0}}},
	&"flint_and_pyrite": {"name": "Flint and Pyrite", "kind": Kind.TOOL, "stack": 1, "size": 0.14,
			"parts": [{"shape": "blade", "r": 0.035, "h": 0.1, "at": Vector3(-0.04, 0, 0), "rot": Vector3(0, 0, 70), "color": C_FLINT},
				{"shape": "box", "size": Vector3(0.06, 0.06, 0.06), "at": Vector3(0.04, 0, 0), "rot": Vector3(10, 20, 0), "color": C_PYRITE, "emit": 0.15}],
			"use": {"primary": {"act": "spark", "cd": 0.6, "chance": 0.35}}},

	&"knife": {"name": "Knife", "kind": Kind.WEAPON, "stack": 1, "size": 0.3, "grip": 0.05,
			"parts": [{"shape": "cyl", "r": 0.016, "h": 0.14, "color": C_WOOD},
				{"shape": "ring", "r": 0.02, "t": 0.008, "at": Vector3(0, 0.05, 0), "color": C_STRING},
				{"shape": "blade", "r": 0.025, "h": 0.15, "at": Vector3(0, 0.14, 0), "color": C_STONE * 1.08}],
			"use": {"primary": {"act": "swipe", "cd": 0.45, "reach": 2.0,
					"gather": {"bush": 2}, "dmg": 14.0, "build": 1.0},
				"secondary": {"act": "jab", "cd": 0.75, "reach": 2.2,
					"gather": {"bush": 1}, "dmg": 24.0, "build": 1.0}}},
	&"crude_pike": {"name": "Crude Pike", "kind": Kind.WEAPON, "stack": 1, "size": 1.9, "grip": 0.6,
			"parts": [{"shape": "cyl", "r": 0.035, "h": 1.8, "color": C_WOOD},
				{"shape": "blade", "r": 0.03, "h": 0.12, "at": Vector3(0, 0.95, 0), "color": C_STONE * 1.08},
				{"shape": "ring", "r": 0.04, "t": 0.01, "at": Vector3(0, 0.86, 0), "color": C_STRING}],
			"use": {"primary": {"act": "jab", "cd": 1.0, "reach": 3.4, "dmg": 30.0, "build": 2.0}}},
	&"crude_dart": {"name": "Crude Dart", "kind": Kind.WEAPON, "stack": 8, "size": 0.7, "grip": 0.25,
			"parts": [{"shape": "cyl", "r": 0.018, "h": 0.62, "color": C_WOOD_LIGHT},
				{"shape": "blade", "r": 0.026, "h": 0.09, "at": Vector3(0, 0.35, 0), "color": C_STONE * 1.08},
				{"shape": "ring", "r": 0.022, "t": 0.008, "at": Vector3(0, 0.28, 0), "color": C_STRING}],
			"use": {"primary": {"act": "throw", "cd": 1.1, "speed": 26.0, "dmg": 34.0, "build": 2.0}}},

	&"crude_workstation": {"name": "Crude Workstation", "kind": Kind.PLACEABLE, "stack": 1, "size": 0.5,
			"station": {"speed": 1.5},
			"parts": [{"shape": "box", "size": Vector3(1.0, 0.12, 0.6), "at": Vector3(0, 0.36, 0), "color": C_WOOD},
				{"shape": "box", "size": Vector3(0.9, 0.72, 0.5), "color": C_STONE_DARK}],
			"use": _PLACE},
	&"fiber_foundation": {"name": "Fiber Foundation", "kind": Kind.PLACEABLE, "stack": 8, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(1, 1, 1), "color": C_FIBER * 0.78}],
			"use": _PLACE},
	&"fiber_wall": {"name": "Fiber Wall", "kind": Kind.PLACEABLE, "stack": 8, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(1, 1, 0.12), "color": C_FIBER * 0.9}],
			"use": _PLACE},
	&"fiber_ceiling": {"name": "Fiber Ceiling / Floor", "kind": Kind.PLACEABLE, "stack": 8, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(1, 0.1, 1), "color": C_FIBER * 0.84}],
			"use": _PLACE},
	&"fiber_door": {"name": "Fiber Door", "kind": Kind.PLACEABLE, "stack": 4, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(1, 2, 0.08), "color": C_FIBER * 0.66}],
			"use": _PLACE},
	&"wooden_foundation": {"name": "Wooden Foundation", "kind": Kind.PLACEABLE, "stack": 8, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(1, 1, 1), "color": C_WOOD}],
			"use": _PLACE},
	&"wooden_wall": {"name": "Wooden Wall", "kind": Kind.PLACEABLE, "stack": 8, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(1, 1, 0.12), "color": C_WOOD_LIGHT}],
			"use": _PLACE},
	&"wooden_ceiling": {"name": "Wooden Ceiling / Floor", "kind": Kind.PLACEABLE, "stack": 8, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(1, 0.1, 1), "color": C_WOOD_LIGHT * 0.92}],
			"use": _PLACE},
	&"wooden_door": {"name": "Wooden Door", "kind": Kind.PLACEABLE, "stack": 4, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(1, 2, 0.08), "color": C_WOOD_DARK}],
			"use": _PLACE},
	&"adobe": {"name": "Adobe Block", "kind": Kind.PLACEABLE, "stack": 16, "size": 0.4,
			"parts": [{"shape": "box", "size": Vector3(1, 1, 1), "color": C_ADOBE}],
			"use": _PLACE},
	&"fiber_sleeping_bag": {"name": "Fiber Sleeping Bag", "kind": Kind.PLACEABLE, "stack": 1, "size": 0.6,
			"parts": [{"shape": "box", "size": Vector3(0.8, 0.12, 1.9), "color": C_FIBER * 0.7},
				{"shape": "box", "size": Vector3(0.7, 0.16, 0.4), "at": Vector3(0, 0.03, -0.7), "color": C_STRING}],
			"use": _PLACE},

	&"fiber_beanie": {"name": "Fiber Beanie", "kind": Kind.WEARABLE, "stack": 1, "size": 0.22,
			"wear": "head",
			"parts": [{"shape": "ball", "r": 0.11, "color": C_FIBER * 0.8},
				{"shape": "ring", "r": 0.11, "t": 0.025, "at": Vector3(0, -0.04, 0), "color": C_STRING}]},
	&"wood_chestplate": {"name": "Wood Chestplate", "kind": Kind.WEARABLE, "stack": 1, "size": 0.5,
			"wear": "body", "bag": 2, "armor": 0.2,
			"parts": [{"shape": "box", "size": Vector3(0.42, 0.48, 0.08), "color": C_WOOD},
				{"shape": "box", "size": Vector3(0.44, 0.04, 0.09), "at": Vector3(0, 0.12, 0.005), "color": C_STRING},
				{"shape": "box", "size": Vector3(0.44, 0.04, 0.09), "at": Vector3(0, -0.1, 0.005), "color": C_STRING}]},
	&"fiber_dress": {"name": "Fiber Dress", "kind": Kind.WEARABLE, "stack": 1, "size": 0.7,
			"wear": "legs", "bag": 4,
			"parts": [{"shape": "cyl", "r": 0.2, "r2": 0.3, "h": 0.6, "color": C_FIBER * 0.78},
				{"shape": "ring", "r": 0.2, "t": 0.02, "at": Vector3(0, 0.28, 0), "color": C_STRING}]},
	&"fiber_belt": {"name": "Fiber Belt", "kind": Kind.WEARABLE, "stack": 1, "size": 0.35,
			"wear": "belt", "hotbar": 2,
			"parts": [{"shape": "ring", "r": 0.16, "t": 0.022, "color": C_FIBER * 0.85},
				{"shape": "box", "size": Vector3(0.06, 0.06, 0.03), "at": Vector3(0, 0, 0.16), "color": C_STRING}]},
	&"fiber_pack": {"name": "Fiber Pack", "kind": Kind.WEARABLE, "stack": 1, "size": 0.55,
			"wear": "shoulders", "layer": "outer", "bag": 12,
			"parts": [{"shape": "box", "size": Vector3(0.36, 0.48, 0.2), "color": C_FIBER * 0.72},
				{"shape": "box", "size": Vector3(0.34, 0.16, 0.06), "at": Vector3(0, -0.1, 0.12), "color": C_FIBER * 0.6},
				{"shape": "box", "size": Vector3(0.04, 0.44, 0.03), "at": Vector3(0.1, 0, -0.11), "color": C_WOOD},
				{"shape": "box", "size": Vector3(0.04, 0.44, 0.03), "at": Vector3(-0.1, 0, -0.11), "color": C_WOOD}]},
	&"sack": {"name": "Sack", "kind": Kind.USABLE, "stack": 1, "size": 0.4, "holds": 8,
			"parts": [{"shape": "ball", "r": 0.17, "color": C_FIBER * 0.8},
				{"shape": "cyl", "r": 0.05, "h": 0.1, "at": Vector3(0, 0.18, 0), "color": C_FIBER * 0.7},
				{"shape": "ring", "r": 0.055, "t": 0.015, "at": Vector3(0, 0.16, 0), "color": C_STRING}],
			"use": {"secondary": {"act": "open_sack", "cd": 0.3}}},
	&"animal_hide": {"name": "Animal Hide", "kind": Kind.RESOURCE, "stack": 100, "size": 0.4,
			"parts": [{"shape": "box", "size": Vector3(0.38, 0.02, 0.28), "rot": Vector3(0, 12, 3), "color": C_HIDE},
				{"shape": "box", "size": Vector3(0.12, 0.021, 0.1), "at": Vector3(0.2, 0.002, 0.1), "rot": Vector3(0, 40, 0), "color": C_HIDE * 0.92},
				{"shape": "box", "size": Vector3(0.12, 0.021, 0.1), "at": Vector3(-0.2, 0.002, -0.08), "rot": Vector3(0, -30, 0), "color": C_HIDE * 0.92}]},
	&"animal_bones": {"name": "Animal Bones", "kind": Kind.RESOURCE, "stack": 100, "size": 0.3,
			"parts": [{"shape": "cyl", "r": 0.016, "h": 0.26, "rot": Vector3(0, 0, 80), "color": C_BONE},
				{"shape": "ball", "r": 0.03, "at": Vector3(0.13, 0.02, 0), "color": C_BONE},
				{"shape": "ball", "r": 0.03, "at": Vector3(-0.13, -0.02, 0), "color": C_BONE},
				{"shape": "cyl", "r": 0.013, "h": 0.2, "at": Vector3(0, 0.0, 0.06), "rot": Vector3(0, 40, 85), "color": C_BONE * 0.95}]},
	&"raw_beef": {"name": "Raw Beef", "kind": Kind.RESOURCE, "stack": 100, "size": 0.18,
			"parts": [{"shape": "box", "size": Vector3(0.16, 0.05, 0.11), "rot": Vector3(0, 15, 0), "color": C_MEAT},
				{"shape": "box", "size": Vector3(0.15, 0.012, 0.03), "at": Vector3(0, 0.027, 0.02), "rot": Vector3(0, 15, 0), "color": C_FAT}]},
	&"wool": {"name": "Wool", "kind": Kind.RESOURCE, "stack": 100, "size": 0.18,
			"parts": [{"shape": "ball", "r": 0.06, "color": C_WOOL},
				{"shape": "ball", "r": 0.05, "at": Vector3(0.06, -0.01, 0.02), "color": C_WOOL * 0.96},
				{"shape": "ball", "r": 0.045, "at": Vector3(-0.05, 0.0, -0.03), "color": C_WOOL * 1.02}]},
	&"feathers": {"name": "Feathers", "kind": Kind.RESOURCE, "stack": 100, "size": 0.2,
			"parts": [{"shape": "blade", "r": 0.03, "h": 0.18, "rot": Vector3(0, 0, 10), "color": Color(0.92, 0.92, 0.88)},
				{"shape": "blade", "r": 0.026, "h": 0.16, "at": Vector3(0.03, 0, 0.01), "rot": Vector3(0, 30, -12), "color": Color(0.22, 0.22, 0.24)}]},
	&"fur": {"name": "Fur", "kind": Kind.RESOURCE, "stack": 100, "size": 0.18,
			"parts": [{"shape": "ball", "r": 0.055, "color": C_FUR},
				{"shape": "ball", "r": 0.045, "at": Vector3(0.05, 0.0, 0.02), "color": C_FUR * 0.85},
				{"shape": "box", "size": Vector3(0.12, 0.02, 0.06), "at": Vector3(0, -0.04, 0), "color": C_FUR * 0.75}]},
	&"fur_coat": {"name": "Fur Coat", "kind": Kind.RESOURCE, "stack": 100, "size": 0.45,
			"parts": [{"shape": "box", "size": Vector3(0.42, 0.035, 0.3), "rot": Vector3(0, 10, 2), "color": C_FUR},
				{"shape": "box", "size": Vector3(0.14, 0.036, 0.11), "at": Vector3(0.22, 0.003, 0.12), "rot": Vector3(0, 35, 0), "color": C_FUR * 0.85},
				{"shape": "box", "size": Vector3(0.14, 0.036, 0.11), "at": Vector3(-0.22, 0.003, -0.1), "rot": Vector3(0, -30, 0), "color": C_FUR * 0.85},
				{"shape": "cyl", "r": 0.03, "r2": 0.008, "h": 0.2, "at": Vector3(-0.3, 0.01, 0.05), "rot": Vector3(0, 0, 80), "color": C_FUR * 0.7}]},
	&"animal_jaw": {"name": "Animal Jaw", "kind": Kind.RESOURCE, "stack": 100, "size": 0.2,
			"parts": [{"shape": "ring", "r": 0.07, "t": 0.016, "rot": Vector3(90, 0, 0), "color": C_BONE},
				{"shape": "crystal", "r": 0.012, "h": 0.04, "at": Vector3(0.05, 0.03, -0.04), "color": C_TOOTH},
				{"shape": "crystal", "r": 0.012, "h": 0.04, "at": Vector3(-0.05, 0.03, -0.04), "color": C_TOOTH},
				{"shape": "crystal", "r": 0.01, "h": 0.03, "at": Vector3(0.0, 0.025, -0.07), "color": C_TOOTH}]},
	&"shark_tooth": {"name": "Shark Tooth", "kind": Kind.RESOURCE, "stack": 100, "size": 0.08,
			"parts": [{"shape": "blade", "r": 0.03, "h": 0.07, "color": C_TOOTH}]},
	&"whale_oil": {"name": "Whale Oil", "kind": Kind.RESOURCE, "stack": 100, "size": 0.22,
			"parts": [{"shape": "cyl", "r": 0.06, "h": 0.16, "color": C_CLAY},
				{"shape": "cyl", "r": 0.025, "h": 0.05, "at": Vector3(0, 0.1, 0), "color": C_CLAY * 0.9},
				{"shape": "cyl", "r": 0.05, "h": 0.01, "at": Vector3(0, 0.075, 0), "color": C_OIL, "emit": 0.1}]},
	&"scales": {"name": "Scales", "kind": Kind.RESOURCE, "stack": 100, "size": 0.12,
			"parts": [{"shape": "cyl", "r": 0.025, "h": 0.006, "rot": Vector3(80, 0, 0), "color": C_SCALE, "emit": 0.1},
				{"shape": "cyl", "r": 0.022, "h": 0.006, "at": Vector3(0.035, -0.01, 0.01), "rot": Vector3(70, 30, 0), "color": C_SCALE * 0.9, "emit": 0.1},
				{"shape": "cyl", "r": 0.02, "h": 0.006, "at": Vector3(-0.03, -0.012, 0.015), "rot": Vector3(60, -20, 0), "color": C_SCALE * 1.05, "emit": 0.1}]},
	&"fish_meat": {"name": "Fish Meat", "kind": Kind.RESOURCE, "stack": 100, "size": 0.18,
			"parts": [{"shape": "box", "size": Vector3(0.17, 0.035, 0.08), "rot": Vector3(0, 10, 0), "color": C_FISH},
				{"shape": "box", "size": Vector3(0.16, 0.036, 0.012), "at": Vector3(0, 0.0, 0.035), "rot": Vector3(0, 10, 0), "color": C_FISH * 0.8}]},
}

static func _static_init() -> void:
	DEFS.merge(HazoScrap.defs())
	DESC.merge(HazoScrap.DESC)
	DEFS.merge(HazoElectrics.defs())
	DESC.merge(HazoElectrics.DESC)
	DEFS.merge(HazoStorage.defs())
	DESC.merge(HazoStorage.DESC)
	DEFS.merge(HazoAlloys.defs())
	DESC.merge(HazoAlloys.DESC)
	DEFS.merge(HazoGuns.defs())
	DESC.merge(HazoGuns.DESC)
	DEFS.merge(HazoWriting.defs())
	DESC.merge(HazoWriting.DESC)
	DEFS.merge(HazoStamping.defs())
	DESC.merge(HazoStamping.DESC)
	DEFS.merge(HazoCast.defs())
	DESC.merge(HazoCast.DESC)
	DEFS.merge(HazoClothes.defs())
	DESC.merge(HazoClothes.DESC)
	var fill := {"act": "fill", "cd": 0.9}
	DEFS[&"pitcher"] = {"name": "Pitcher", "kind": Kind.USABLE, "stack": 1, "size": 0.3,
			"parts": _pitcher_parts(0, C_WATER), "use": {"secondary": fill}}
	for sea in [false, true]:
		for n in range(1, PITCHER_UNITS + 1):
			var id := pitcher_id(n, sea)
			var drink := {"act": "drink", "cd": 1.0, "water": 4.0 if sea else 20.0,
					"returns": pitcher_id(n - 1, sea), "sea": sea}
			DEFS[id] = {"name": "%s Pitcher %d/%d" % ["Seawater" if sea else "Water", n, PITCHER_UNITS],
					"kind": Kind.USABLE, "stack": 1, "size": 0.3,
					"parts": _pitcher_parts(n, C_SEAWATER if sea else C_WATER),
					"use": {"primary": drink, "secondary": fill}}
			DESC[id] = ("Sea water. Drinking it makes you sick and thirstier. Still fine for clay."
					if sea else "Fresh water, %d drinks left. Left click drinks." % n)

static func pitcher_id(n: int, sea: bool) -> StringName:
	if n <= 0:
		return &"pitcher"
	return StringName("pitcher_%s%d" % ["sea_" if sea else "", n])

static func pitcher_fill(id: StringName) -> Array:
	var s := str(id)
	if s == "pitcher":
		return [0, false]
	if s.begins_with("pitcher_sea_"):
		return [int(s.trim_prefix("pitcher_sea_")), true]
	if s.begins_with("pitcher_"):
		return [int(s.trim_prefix("pitcher_")), false]
	return [-1, false]

static func _pitcher_parts(n: int, water: Color) -> Array:
	var parts := [{"shape": "cyl", "r": 0.1, "h": 0.26, "color": C_FIBER * 0.8},
		{"shape": "ring", "r": 0.1, "t": 0.014, "at": Vector3(0, 0.08, 0), "color": C_STRING},
		{"shape": "ring", "r": 0.1, "t": 0.014, "at": Vector3(0, -0.06, 0), "color": C_STRING},
		{"shape": "ring", "r": 0.045, "t": 0.012, "at": Vector3(0.11, 0.02, 0), "rot": Vector3(90, 0, 0), "color": C_STRING}]
	if n > 0:
		parts.append({"shape": "cyl", "r": 0.09, "h": 0.012,
				"at": Vector3(0, -0.12 + 0.24 * float(n) / PITCHER_UNITS, 0), "color": water})
	return parts

static var DESC := {
	&"rock": "A hand-filling rock. Your first tool: knocks wood off trunks and stone off rocks.",
	&"pebble": "A small stone from near the water.",
	&"twig": "A thin twig. Four make a stick.",
	&"branch": "A fallen branch, found where trees grow.",
	&"yellow_grass": "Tall yellow grass. Pull it for fiber.",
	&"wood": "Rough wood chopped from a trunk.",
	&"stone": "A chunk of stone knocked off a rock.",
	&"fiber": "Grass fibre, for string and weaves.",
	&"berries": "Sweet and a little juicy. Eat them.",
	&"bramble": "Thorny cuttings from a bush.",
	&"quartz_shard": "A glowing pink-white shard from a quartz patch in rock. Hard enough to sharpen stone.",
	&"pyrite_nugget": "A shiny gold nugget from a pyrite patch in rock.",
	&"cobble": "A fist-sized piece of stone.",
	&"string": "Twisted fibre. Ties heads to handles.",
	&"weave_patch": "A small square of woven fibre.",
	&"large_weave": "A big woven mat, for walls and floors.",
	&"stick": "A straight stick.",
	&"shaft": "A sturdy handle. The base of most tools.",
	&"pole": "A long pole, for building and pikes.",
	&"sharpened_cobble": "Cobble knapped to an edge. Axe and pick heads.",
	&"sharpened_pebble": "A pebble knapped to a point. Knife and dart tips.",
	&"flattened_cobble": "Cobble beaten flat. Hammer heads.",
	&"hammer": "A wooden mallet. Crafting needs it.",
	&"sharpener": "A quartz whetstone. Sharpens stone.",
	&"large_hammer": "A heavy stone hammer. Breaks rock well.",
	&"crude_pick": "A stone pick. Breaks rock best.",
	&"doublehammer": "Two heads, one heavy swing. Breaks rock hard, slowly.",
	&"cutter_axe": "Two blades. Chops wood fastest.",
	&"crude_axe": "A blade and a hammer face. Good on wood, fair on rock.",
	&"mini_pick": "Small and quick. Many light hits.",
	&"knife": "Swipe, or jab hard.",
	&"crude_pike": "A long jab that keeps them at a distance.",
	&"crude_dart": "Thrown. Pick it up again where it lands.",
	&"crude_workstation": "A rough bench. Crafts more, and crafts faster.",
	&"fiber_foundation": "Poles and woven mats: the base of a building, 1 x 1 x 1 m.",
	&"fiber_wall": "A woven wall on the edge of a foundation.",
	&"fiber_ceiling": "A woven ceiling, or a floor for the storey above. The weakest piece.",
	&"fiber_door": "A woven door, two blocks tall, on a hinge.",
	&"wooden_foundation": "A solid wooden base, 1 x 1 x 1 m. Twice as tough as fiber.",
	&"wooden_wall": "A wooden wall on the edge of a foundation.",
	&"wooden_ceiling": "A wooden ceiling, or a floor for the storey above.",
	&"wooden_door": "A wooden door, two blocks tall, on a hinge.",
	&"adobe": "A block of sun-dried mud. Stacks on the ground and on itself.",
	&"fiber_sleeping_bag": "Lay it down: when you die you can wake up here.",
	&"fiber_beanie": "A woven cap. Keeps your head warm, one day.",
	&"wood_chestplate": "Wood strapped to your chest: hits hurt a fifth less, and two more bag slots.",
	&"fiber_dress": "A long woven dress with deep folds: four more bag slots.",
	&"fiber_belt": "Things hang off it: two more hotbar slots.",
	&"fiber_pack": "A woven pack on a wood frame: twelve more bag slots.",
	&"sack": "Holds eight slots of things in one. Right click to open it. No sacks in sacks.",
	&"dirt": "Earth, dug up.",
	&"sand": "Dug-up sand.",
	&"terracotta": "Hard red earth from deep under the desert.",
	&"flint": "A sharp, dark stone found in gravel. Sparks against pyrite.",
	&"animal_hide": "Skin off an animal's body. The bigger the animal, the more of it.",
	&"animal_bones": "Bones from an animal's body.",
	&"raw_beef": "Raw meat from a cow or a bull.",
	&"wool": "Fleece from a sheep or an alpaca.",
	&"feathers": "A handful of feathers.",
	&"fur": "Loose fur from a fox, a wolf or a husky.",
	&"fur_coat": "A whole furred pelt, taken off in one piece. Not something to wear as it is.",
	&"animal_jaw": "A wolf's or a husky's jaw, still full of sharp teeth.",
	&"shark_tooth": "A shark's tooth: a small, serrated edge.",
	&"whale_oil": "Oil rendered from a whale.",
	&"scales": "Scales from a fish.",
	&"fish_meat": "Raw meat from anything in the sea.",
	&"clay": "Wet dirt, worked smooth. Shapes into bowls and cups.",
	&"water": "Any filled pitcher or cup of water.",
	&"fresh_water": "Fresh water: a pitcher filled from a river or lake, or a cup of water.",
	&"bowl": "A clay bowl.",
	&"bowl_of_berries": "A proper meal. Fills you up and heals a little.",
	&"cup": "A clay cup.",
	&"cup_of_water": "One drink of water.",
	&"berry_juice": "Sweet, and it quenches thirst.",
	&"pitcher": "Hold right click at the water's edge to fill it. Not from the sea.",
	&"crude_hoe": "Digs: sand fastest, then dirt and grass. Not stone.",
	&"flint_and_pyrite": "Strike it for sparks. Not every strike catches.",
}

static func description(id: StringName) -> String:
	return str(DESC.get(id, ""))

static func exists(id: StringName) -> bool:
	return DEFS.has(id)

static func def(id: StringName) -> Dictionary:
	return DEFS.get(id, {})

static func display_name(id: StringName) -> String:
	if str(id).contains(":") or id == &"oil":
		return HazoCrafting.input_name(id)
	return str(def(id).get("name", id))

const STACK_MAX := 10000

static func max_stack(id: StringName) -> int:
	return STACK_MAX if int(def(id).get("stack", 1)) > 1 else 1

const _BASE_MASS := {
	&"twig": 0.25, &"branch": 1.0, &"wood": 1.0, &"stone": 2.0, &"pebble": 0.2,
	&"fiber": 0.1, &"yellow_grass": 0.1, &"berries": 0.1, &"bramble": 0.3,
	&"quartz_shard": 0.2, &"pyrite_nugget": 0.3, &"coke": 1.0, &"rock": 2.0,
	&"water": 1.0, &"clay": 1.0, &"scrap_ingot": 1.5, &"gear": 0.5,
	&"rusty_parts": 0.6, &"motor": 3.0, &"battery": 1.0, &"electrical_component": 0.2,
	&"scrap_sheet": 1.5, &"assorted_metals": 0.8, &"flint": 0.3,
	&"animal_hide": 1.5, &"animal_bones": 0.8, &"raw_beef": 0.5, &"wool": 0.2,
	&"feathers": 0.05, &"fur": 0.3, &"fur_coat": 2.0, &"animal_jaw": 0.6,
	&"shark_tooth": 0.05, &"whale_oil": 1.0, &"scales": 0.05, &"fish_meat": 0.3,
	&"wires": 0.3, &"electric_parts": 0.15, &"circuitry": 0.1, &"resistor": 0.01,
	&"transformer": 1.2, &"inductor": 0.05, &"capacitor": 0.02, &"diode": 0.01,
	&"fuse": 0.01, &"old_bulb": 0.05, &"rubber": 0.3, &"duck_tape": 0.3, &"screws": 0.01,
	&"spring": 0.02, &"crude_oil": 1.0, &"alternator": 5.0, &"fuel_can": 1.5,
	&"small_engine": 12.0, &"bare_copper_wire": 0.25,
	&"copper_nugget": 0.3, &"tin_nugget": 0.25, &"zinc_nugget": 0.25, &"iron_nugget": 0.3,
	&"aluminum_nugget": 0.1, &"lead_nugget": 0.4, &"coal": 0.3, &"charcoal": 0.2,
	&"ingot": 1.5, &"recipe_note": 0.05,
	&"sulfur": 0.2, &"sulfur_powder": 0.1, &"gunpowder": 0.1, &"molten_lead": 1.6,
	&"basic_gun_parts": 0.4, &"l12_magazine": 0.3, &"crude_pellets": 0.01, &"crude_shells": 0.04,
	&"zipper": 1.4, &"sprayer": 2.0, &"splitter_gun": 3.2,
}
static var _mass := {}

static func mass(id: StringName) -> float:
	if _mass.has(id):
		return _mass[id]
	if _BASE_MASS.has(id):
		_mass[id] = float(_BASE_MASS[id])
		return _mass[id]
	_mass[id] = -1.0
	var m := -1.0
	for r in HazoCrafting.RECIPES:
		if StringName(r["out"]) != id:
			continue
		var sum := 0.0
		var ok := true
		for k in r["in"]:
			var part := mass(StringName(k))
			if part < 0.0:
				ok = false
				break
			sum += part * float(r["in"][k])
		if ok:
			m = sum / maxf(float(r.get("n", 1)), 1.0)
			break
	if m < 0.0:
		var size := float(def(id).get("size", 0.3))
		m = maxf(snappedf(size * size * 6.0, 0.05), 0.05)
	_mass[id] = m
	return m

static func count_text(n: int) -> String:
	if n < 10000:
		return str(n)
	return "%dK" % (n / 1000)

static func kind(id: StringName) -> int:
	return int(def(id).get("kind", Kind.RESOURCE))

static func prefers_hotbar(id: StringName) -> bool:
	return kind(id) != Kind.RESOURCE and kind(id) != Kind.WEARABLE

static func wear(id: StringName) -> String:
	return str(def(id).get("wear", ""))

const RARITIES := ["Common", "Rare", "Epic", "Ultra", "Insane", "Legendary"]

static func rarity(id: StringName) -> int:
	var d := def(id)
	if d.has("rarity"):
		return clampi(int(d["rarity"]), 1, RARITIES.size())
	var s := str(id)
	for pre in ["cast_", "salvage_", "refit_"]:
		if s.begins_with(pre):
			return 2
	return 1

const LAYERS := ["under", "mid", "outer", "armour"]

static func layer(id: StringName) -> int:
	var d := def(id)
	if d.has("layer"):
		return maxi(0, LAYERS.find(str(d["layer"])))
	return 3 if d.has("armor") else 0

static func holds(id: StringName) -> int:
	return int(def(id).get("holds", 0))

static func action(id: StringName, primary: bool) -> Dictionary:
	var use: Dictionary = def(id).get("use", {})
	return use.get("primary" if primary else "secondary", {})

static var _meshes := {}

static func look(id: StringName) -> Dictionary:
	if _meshes.has(id):
		return _meshes[id]
	var d := def(id)
	var out := {}
	var mesh: Mesh = null
	if d.has("parts"):
		mesh = HazoItemModels.build(d["parts"])
	elif d.has("model"):
		var raw: Mesh = load(str(d["model"]))
		if raw != null:
			mesh = HazoPackImport.prepare(raw, false, not str(d["model"]).begins_with(LOAF))
			var tint: Color = d.get("tint", Color(1, 1, 1))
			var recolor: Variant = d.get("recolor")
			if tint != Color(1, 1, 1) or recolor != null:
				for si in mesh.get_surface_count():
					var m := mesh.surface_get_material(si) as ShaderMaterial
					if m != null and m.get_shader_parameter("albedo_color") != null:
						m = m.duplicate()
						m.set_shader_parameter("albedo_color", recolor if recolor != null
								else (m.get_shader_parameter("albedo_color") as Color) * tint)
						mesh.surface_set_material(si, m)
	if mesh != null:
		var ab := mesh.get_aabb()
		var longest := maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
		out = {"mesh": mesh, "scale": float(d.get("size", 0.3)) / maxf(longest, 0.001),
				"aabb": ab}
	_meshes[id] = out
	return out
