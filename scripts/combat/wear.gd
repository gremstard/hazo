class_name HazoWear
extends RefCounted

const HIT := 1.0
const ARMOURED := 3.0
const BLOCKED := 4.0
const PARRIED := 6.0
const RATIO_MIN := 0.5
const RATIO_MAX := 2.0

const DURABILITY := {1: 120.0, 2: 260.0}
const HARDNESS := {"scrap": 1.0, "cast": 2.0, "salvage": 2.0, "refit": 2.0}

static func wears(id: StringName) -> bool:
	return id != &"" and not HazoCombat.class_of(id).is_empty() and max_of(id) > 0.0

static func hardness(id: StringName) -> float:
	if id == &"":
		return 0.0
	var d := HazoItems.def(id)
	if d.has("hard"):
		return float(d["hard"])
	return float(HARDNESS.get(str(id).get_slice("_", 0), 1.0))

static func max_of(id: StringName) -> float:
	var d := HazoItems.def(id)
	if d.has("dur"):
		return float(d["dur"])
	return float(DURABILITY.get(int(hardness(id)), DURABILITY[1]))

static func left(s: Dictionary) -> float:
	return float(s.get("d", max_of(s.get("id", &""))))

static func on_player(result: int, att: StringName, victim_held: StringName, armour: float) -> float:
	match result:
		HazoCombat.Result.HIT:
			return HIT * (1.0 + ARMOURED * armour)
		HazoCombat.Result.BLOCK, HazoCombat.Result.BREAK:
			return BLOCKED * ratio(att, victim_held)
		HazoCombat.Result.PARRY:
			return PARRIED * ratio(att, victim_held)
	return 0.0

static func ratio(att: StringName, guard: StringName) -> float:
	var g := maxf(hardness(guard), 1.0) if guard != &"" else 1.0
	return clampf(g / maxf(hardness(att), 0.1), RATIO_MIN, RATIO_MAX)
