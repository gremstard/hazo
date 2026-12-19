class_name HazoDecay
extends RefCounted

const TICK := 30.0
const DELAY := 3600.0

const HOURS := {"fiber": 6.0, "wood": 12.0, "clay": 16.0, "metal": 24.0}

const MATERIAL := {
	&"crude_workstation": "wood", &"table": "wood", &"campfire": "wood",
	&"woven_basket": "fiber", &"stick_crate": "wood",
	&"adobe": "clay", &"crude_stove": "clay", &"fire_table": "clay", &"furnace": "clay",
	&"cast_anvil": "metal",
}

static func material(type: StringName) -> String:
	if MATERIAL.has(type):
		return MATERIAL[type]
	var s := str(type)
	if s.begins_with("fiber_"):
		return "fiber"
	if s.begins_with("wooden_"):
		return "wood"
	return "metal"

static func hours(type: StringName) -> float:
	return float(HOURS[material(type)])

static func tick(b: HazoBuilding, dt: float) -> Array:
	var gone := []
	for p in b.pieces.values():
		var type: StringName = p["type"]
		if HazoPower.is_link(type) or not HazoBuilding.PIECES.has(type):
			continue
		if HazoPower.guarded(b, HazoPower.centre(p)):
			p["idle"] = 0.0
			continue
		var t0 := float(p.get("idle", 0.0))
		var t1 := t0 + dt
		p["idle"] = t1
		var span := hours(type) * 3600.0
		var f0 := clampf((t0 - DELAY) / span, 0.0, 1.0)
		var f1 := clampf((t1 - DELAY) / span, 0.0, 1.0)
		var loss := float(HazoBuilding.PIECES[type]["hp"]) * (f1 * f1 - f0 * f0)
		if loss <= 0.0:
			continue
		p["hp"] = float(p.get("hp", 0.0)) - loss
		if float(p["hp"]) <= 0.0:
			gone.append(int(p["id"]))
	return gone
