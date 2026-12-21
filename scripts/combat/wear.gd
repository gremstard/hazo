class_name HazoWear
extends RefCounted

const HIT := 1.0
const ARMOURED := 3.0
const BLOCKED := 4.0
const REVERSED := 6.0
const SHIELD := 3.0
const GEAR_PER_DMG := 0.1
const RATIO_MIN := 0.5
const RATIO_MAX := 2.0

const DURABILITY := {1: 120.0, 2: 260.0}
const TOOL_DURABILITY := {1: 200.0, 2: 400.0}
const GEAR_DURABILITY := {1: 150.0, 2: 300.0}
const HARDNESS := {"scrap": 1.0, "cast": 2.0, "salvage": 2.0, "refit": 2.0}

static func kind_of(id: StringName) -> String:
	if id == &"" or not HazoItems.exists(id) or int(HazoItems.def(id).get("stack", 1)) != 1:
		return ""
	if not HazoCombat.class_of(id).is_empty():
		return "weapon"
	if HazoItems.kind(id) == HazoItems.Kind.TOOL:
		return "tool"
	if HazoItems.def(id).has("wear"):
		return "gear"
	return ""

static func wears(id: StringName) -> bool:
	return not kind_of(id).is_empty() and max_of(id) > 0.0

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
	var table: Dictionary = {"tool": TOOL_DURABILITY, "gear": GEAR_DURABILITY}.get(kind_of(id), DURABILITY)
	return float(table.get(int(hardness(id)), table[1]))

static func max_of_slot(s: Dictionary) -> float:
	if s.is_empty():
		return 0.0
	var full := max_of(s.get("id", &""))
	var key := str(s.get("m", ""))
	if HazoAlloys.is_key(key):
		full *= float(HazoCast.factors(key, HazoAlloys.world_seed)["dur"])
	return full

static func left(s: Dictionary) -> float:
	return float(s.get("d", max_of_slot(s)))

static func on_player(result: int, att: StringName, victim_held: StringName, armour: float) -> float:
	match result:
		HazoCombat.Result.HIT:
			return HIT * (1.0 + ARMOURED * armour)
		HazoCombat.Result.BLOCK, HazoCombat.Result.BREAK:
			return BLOCKED * ratio(att, victim_held)
		HazoCombat.Result.REVERSE:
			return REVERSED * ratio(att, victim_held)
	return 0.0

static func on_shield(att: StringName, shield: StringName) -> float:
	return SHIELD * clampf(maxf(hardness(att), 1.0) / maxf(hardness(shield), 0.1), RATIO_MIN, RATIO_MAX)

static func on_gear(id: StringName, dmg: float) -> float:
	return dmg * GEAR_PER_DMG * (1.0 + ARMOURED * float(HazoItems.def(id).get("armor", 0.0)))

static func wear_out(p: HazoPlayer, slots: Array, i: int, amount: float, point: Vector3) -> bool:
	if amount <= 0.0 or i < 0 or i >= slots.size() or slots[i].is_empty():
		return false
	var s: Dictionary = slots[i]
	if not wears(s["id"]):
		return false
	var d := left(s) - amount
	if d > 0.0:
		s["d"] = d
		return false
	var id: StringName = s["id"]
	slots[i] = {}
	if is_same(slots, p.inventory.gear):
		for spilled in p.inventory.fit_to_gear():
			Net.items.drop_slot(spilled, p.global_position + p.global_transform.basis.z * -0.6)
	p.inventory.changed.emit()
	Net.weapon_broke(p.owner_peer, str(id), point)
	return true

static func ratio(att: StringName, guard: StringName) -> float:
	var g := maxf(hardness(guard), 1.0) if guard != &"" else 1.0
	return clampf(g / maxf(hardness(att), 0.1), RATIO_MIN, RATIO_MAX)
