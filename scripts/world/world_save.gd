class_name HazoWorldSave
extends RefCounted

const FORMAT := 1

static func collect(world: Node) -> Dictionary:
	var out := {"format": FORMAT}
	var players: Dictionary = world.get("saved_players").duplicate()
	if Session.players != null:
		for n in Session.players.get_children():
			var p := n as HazoPlayer
			if p == null:
				continue
			var name := player_name(p.owner_peer)
			if name != "":
				players[name] = player_record(p)
	out["players"] = players
	var g: HazoGroundItems = world.get("ground_items")
	if g != null:
		out["ground"] = {"taken": g.taken.keys(), "dropped": g.dropped.values(),
				"next_drop": g._next_drop}
	var b: HazoBuilding = world.get("building_node")
	if b != null:
		out["building"] = {"pieces": b.pieces.values(), "next_id": b._next_id}
	var w: HazoWorked = world.get("worked_node")
	if w != null:
		out["worked"] = w.to_save()
	var bd: HazoBodies = world.get("bodies_node")
	if bd != null:
		out["bodies"] = bd.to_save()
	var lt: HazoLoot = world.get("loot_node")
	if lt != null:
		out["loot"] = lt.to_save()
	out["terrain"] = Net.terrain_edits
	out["alloys"] = Net.alloys.to_save()
	return JSON.from_native(out, false)

static func apply(world: Node, encoded: Variant) -> void:
	var s = JSON.to_native(encoded, false)
	if not (s is Dictionary):
		return
	var g: HazoGroundItems = world.get("ground_items")
	if g != null and s.has("ground"):
		var gs: Dictionary = s["ground"]
		for k in gs.get("taken", []):
			g.taken[str(k)] = true
		g.on_state({"taken": gs.get("taken", []), "dropped": gs.get("dropped", [])})
		g._next_drop = maxi(g._next_drop, int(gs.get("next_drop", 1)))
	if Net.building != null and s.has("building"):
		var pieces: Array = s["building"].get("pieces", [])
		Net.building.on_state(pieces)
		Net.building._next_id = maxi(Net.building._next_id, int(s["building"].get("next_id", 1)))
	if Net.worked != null and s.has("worked"):
		Net.worked.from_save(s["worked"])
	if Net.bodies != null and s.get("bodies") is Dictionary:
		Net.bodies.from_save(s["bodies"])
	if Net.loot != null and s.get("loot") is Dictionary:
		Net.loot.from_save(s["loot"])
	if s.get("terrain") is Array:
		Net.terrain_edits = s["terrain"]
	if s.get("alloys") is Dictionary:
		Net.alloys.from_save(s["alloys"])

static func players_of(encoded: Variant) -> Dictionary:
	var s = JSON.to_native(encoded, false)
	if s is Dictionary and s.get("players") is Dictionary:
		return s["players"]
	return {}

static func player_name(peer: int) -> String:
	return str(Net.roster.get(peer, "")).strip_edges()

static func player_record(p: HazoPlayer) -> Dictionary:
	return {"pos": p.global_position, "yaw": p._yaw, "inv": p.inventory.to_wire(),
			"slot": p.held_slot, "health": p.net_health, "food": p.net_food,
			"water": p.net_water, "stamina": p.net_stamina, "status": p.net_status,
			"death_cause": p.net_death_cause, "death_spot": p.net_death_spot}

static func restore_player(p: HazoPlayer, r: Dictionary) -> void:
	var inv: Array = r.get("inv", [])
	if inv.size() >= 2:
		for place in inv:
			for i in (place as Array).size():
				var slot: Array = place[i]
				if slot.is_empty():
					continue
				var id := StringName(slot[0])
				if HazoItems.RENAMED.has(id):
					slot[0] = str(HazoItems.RENAMED[id])
				elif not HazoItems.exists(id):
					place[i] = []
		p.inventory.from_wire(inv)
		p.inventory.fit_to_gear()
	p._yaw = float(r.get("yaw", p._yaw))
	p.net_health = float(r.get("health", p.net_health))
	p.net_food = float(r.get("food", p.net_food))
	p.net_water = float(r.get("water", p.net_water))
	p.net_stamina = float(r.get("stamina", p.net_stamina))
	p.net_status = int(r.get("status", 0))
	p.net_death_cause = str(r.get("death_cause", p.net_death_cause))
	var spot = r.get("death_spot")
	if spot is Vector3:
		p.net_death_spot = spot
	if p.owner_peer != p.multiplayer.get_unique_id():
		Net.send_inventory(p.owner_peer, p.inventory.to_wire())
