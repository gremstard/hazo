class_name HazoAnvil
extends RefCounted

const MEND := 0.05
const PER_INGOT := 0.25

static func strike(p: Dictionary, tool: StringName) -> bool:
	if tool != &"smithing_hammer" or not HazoBench.is_anvil(p.get("type", &"")):
		return false
	var slots: Array = p.get("slots", [])
	if slots.size() < 2 or slots[0].is_empty():
		return false
	var s: Dictionary = slots[0]
	var metal := HazoMetals.of(s)
	var full := HazoWear.max_of(s["id"])
	if metal == &"" or full <= 0.0 or HazoWear.left(s) >= full:
		return false
	if HazoMetals.hardness(metal) > HazoMetals.hardness(StringName(p.get("m", &"scrap"))):
		return false
	var need := MEND / PER_INGOT
	if float(p.get("credit", 0.0)) < need - 0.0001:
		var ing: Dictionary = slots[1]
		if ing.is_empty() or ing["id"] != HazoMetals.ingot(metal):
			return false
		ing["n"] = int(ing["n"]) - 1
		if int(ing["n"]) <= 0:
			slots[1] = {}
		p["credit"] = float(p.get("credit", 0.0)) + 1.0
	p["credit"] = float(p["credit"]) - need
	s["d"] = minf(full, HazoWear.left(s) + full * MEND)
	if is_equal_approx(float(s["d"]), full):
		s.erase("d")
	return true
