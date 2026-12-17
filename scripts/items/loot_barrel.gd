class_name HazoLootBarrel
extends Node3D

func hazo_armor() -> float:
	return 0.5

func hazo_hit_sound() -> String:
	return "metal"

func hazo_hit(info: Dictionary) -> void:
	if Net.loot != null:
		Net.loot.server_hit(str(name), float(info.get("dmg", 0.0)),
				info.get("point", global_position), info.get("normal", Vector3.UP))
