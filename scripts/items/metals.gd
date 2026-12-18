class_name HazoMetals
extends RefCounted

const METALS := {
	&"scrap": {"name": "Scrap", "hardness": 1, "ingot": &"scrap_ingot"},
}

const _ALSO := [&"blade", &"smithing_hammer", &"filer", &"screwdriver", &"pipe", &"gear"]

static func of_id(id: StringName) -> StringName:
	var d := HazoItems.def(id)
	if d.has("metal"):
		return StringName(d["metal"])
	var s := str(id)
	for pre in ["scrap_", "cast_", "salvage_", "refit_"]:
		if s.begins_with(pre):
			return &"scrap"
	return &"scrap" if _ALSO.has(id) else &""

static func of(s: Dictionary) -> StringName:
	if s.is_empty():
		return &""
	if s.has("m"):
		return StringName(s["m"])
	return of_id(s["id"])

static func hardness(metal: StringName) -> int:
	return int(METALS.get(metal, {}).get("hardness", 0))

static func ingot(metal: StringName) -> StringName:
	return METALS.get(metal, {}).get("ingot", &"")

static func of_ingot(id: StringName) -> StringName:
	for m in METALS:
		if METALS[m]["ingot"] == id:
			return m
	return &""
