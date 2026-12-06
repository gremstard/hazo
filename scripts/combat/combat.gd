class_name HazoCombat
extends RefCounted

enum Result { HIT, BLOCK, PARRY, BREAK }

const MELEE := ["hit", "swing", "jab", "swipe", "overhead"]

const BLOCK_WEAPON := 0.6
const BLOCK_TOOL := 0.35

static func block_of(id: StringName) -> float:
	if id == &"":
		return 0.0
	var d := HazoItems.def(id)
	if d.has("block"):
		return clampf(float(d["block"]), 0.0, 1.0)
	var melee := false
	for primary in [true, false]:
		if str(HazoItems.action(id, primary).get("act", "")) in MELEE:
			melee = true
	if not melee:
		return 0.0
	return BLOCK_WEAPON if HazoItems.kind(id) == HazoItems.Kind.WEAPON else BLOCK_TOOL

static func in_guard(at: Vector3, facing: Vector3, from: Vector3, arc_deg: float) -> bool:
	var to := from - at
	to.y = 0.0
	facing.y = 0.0
	if to.length() < 0.05 or facing.length() < 0.01:
		return true
	return facing.normalized().angle_to(to.normalized()) <= deg_to_rad(arc_deg)

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0

static func defend(victim: HazoPlayer, dmg: float, from: Vector3, melee := true) -> Dictionary:
	var c := victim.survival
	if not victim.guarding or not in_guard(victim.global_position, victim.facing(), from, c.guard_arc):
		return {"result": Result.HIT, "dmg": dmg}
	if now() - victim.guard_since <= c.parry_window:
		return {"result": Result.PARRY, "dmg": 0.0}
	var stopped := dmg * block_of(victim.held_id())
	var cost := stopped * c.block_stamina
	if victim.vitals == null or victim.net_stamina >= cost:
		if victim.vitals != null:
			victim.vitals.spend(cost)
		return {"result": Result.BLOCK, "dmg": dmg - stopped}
	var covered := victim.net_stamina / cost if cost > 0.0 else 1.0
	victim.vitals.spend(victim.net_stamina + 1.0)
	victim.break_guard(c.guard_break_lock)
	return {"result": Result.BREAK, "dmg": dmg - stopped * covered}

static func strike_player(victim: HazoPlayer, dmg: float, from: Vector3, point: Vector3,
		cause: String, attacker_peer := 0, melee := true) -> int:
	if dmg <= 0.0 or victim == null or victim.is_dead() or victim.vitals == null:
		return -1
	var r := defend(victim, dmg, from, melee)
	var result: int = r["result"]
	var taken := float(r["dmg"]) * (1.0 - victim.inventory.armor())
	if taken > 0.0:
		victim.vitals.damage(taken, cause)
		if taken >= victim.survival.bleed_from and not victim.is_protected() and not victim.is_dead():
			victim.vitals.add_status(HazoVitals.Status.BLEEDING, victim.survival.bleed_seconds)
	var stagger := 0.0
	if result == Result.PARRY and melee:
		stagger = victim.survival.parry_stagger
		if attacker_peer != 0 and Net.use != null:
			Net.use.stagger(attacker_peer, stagger)
	var normal := from - point
	normal.y = 0.0
	normal = normal.normalized() if normal.length() > 0.01 else Vector3.UP
	Net.combat_fx(victim.owner_peer, attacker_peer, point, normal, result, taken, stagger)
	return result
