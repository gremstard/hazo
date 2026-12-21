class_name HazoBench
extends RefCounted

const ANVILS := [&"cast_anvil"]
const ANVIL_ROLES := ["item", "ingots"]

static func is_anvil(type: StringName) -> bool:
	return ANVILS.has(type)

static func tier(type: StringName) -> int:
	var st: Dictionary = HazoItems.def(type).get("station", {})
	return 0 if st.is_empty() else int(st.get("tier", 1))

static func has_slots(type: StringName) -> bool:
	return is_anvil(type) or tier(type) > 0

static func job_of(tool: StringName) -> StringName:
	for k in HazoCrafting.TOOL_ALIASES:
		if (HazoCrafting.TOOL_ALIASES[k] as Array).has(tool):
			return k
	return tool

static func roles(type: StringName) -> Array:
	if is_anvil(type):
		return ANVIL_ROLES
	var t := tier(type)
	var out := []
	for r in HazoCrafting.RECIPES:
		var need := HazoCrafting.needs_tier(r)
		if need < 1 or need > t:
			continue
		for tool in r.get("tools", []):
			var j := job_of(tool)
			if not out.has(str(j)):
				out.append(str(j))
	return out

static func fresh(type: StringName) -> Dictionary:
	var slots := []
	for _r in roles(type):
		slots.append({})
	var p := {"slots": slots}
	if is_anvil(type):
		p["m"] = &"scrap"
		p["credit"] = 0.0
	return p

static func pad(p: Dictionary) -> void:
	if not (p.get("slots") is Array):
		p.merge(fresh(p.get("type", &"")))
	while (p["slots"] as Array).size() < roles(p["type"]).size():
		(p["slots"] as Array).append({})

static func accepts(type: StringName, i: int, id: StringName) -> bool:
	var r := roles(type)
	if i < 0 or i >= r.size():
		return false
	match str(r[i]):
		"item":
			return HazoWear.wears(id) and HazoMetals.of_id(id) != &""
		"ingots":
			return HazoMetals.of_ingot(id) != &"" or id == &"ingot"
	var job := StringName(r[i])
	return (HazoCrafting.TOOL_ALIASES.get(job, [job]) as Array).has(id)

static func hints(type: StringName) -> Array:
	var out := []
	for r in roles(type):
		out.append({"item": "to mend", "ingots": "ingots"}.get(str(r), ""))
	return out

static func ghosts(type: StringName) -> Array:
	var out := []
	for r in roles(type):
		out.append(&"" if is_anvil(type) else StringName(r))
	return out
