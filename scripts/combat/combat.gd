class_name HazoCombat
extends RefCounted

enum Result { HIT, BLOCK, REVERSE, BREAK }

const REVERSE_PAIR := 0.15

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

static func class_of(id: StringName) -> String:
	return str(HazoItems.def(id).get("class", "")) if id != &"" else ""

const BEATS := {"heavy": "ranged", "ranged": "technical", "technical": "heavy"}

static func triangle(att: String, def: String, c: SurvivalConfig) -> float:
	if att.is_empty() or def.is_empty():
		return 1.0
	if BEATS.get(att, "") == def:
		return c.triangle_win
	if BEATS.get(def, "") == att:
		return c.triangle_lose
	return 1.0

static func blow_of(id: StringName, act: Dictionary) -> Dictionary:
	return {"dmg": float(act.get("dmg", 0.0)), "class": class_of(id),
			"wound": str(act.get("wound", "")), "knock": float(act.get("knock", 0.0)),
			"act": str(act.get("act", "")), "item": str(id), "charge": false}

static func is_head(victim: HazoPlayer, point: Vector3) -> bool:
	return point.y >= victim.eye_position().y - victim.survival.head_from_eye

static func defend(victim: HazoPlayer, dmg: float, from: Vector3, melee := true,
		blow := {}) -> Dictionary:
	var c := victim.survival
	var front := in_guard(victim.global_position, victim.facing(), from, c.guard_arc)
	var held := victim.held_id()
	if melee and front and now() - victim.reverse_at <= c.reverse_window and block_of(held) > 0.0:
		return {"result": Result.REVERSE, "dmg": 0.0}
	if not victim.guarding or not front:
		var passive := float(HazoItems.def(held).get("passive_block", 0.0)) if held != &"" else 0.0
		if passive > 0.0 and front and not victim.is_dead():
			var stopped := dmg * passive
			if victim.vitals != null and victim.net_stamina >= stopped * c.passive_block_stamina:
				victim.vitals.spend(stopped * c.passive_block_stamina)
				return {"result": Result.BLOCK, "dmg": dmg - stopped}
		return {"result": Result.HIT, "dmg": dmg}
	if bool(blow.get("charge", false)) and class_of(held) == "ranged":
		victim.break_guard(c.guard_break_lock)
		return {"result": Result.BREAK, "dmg": dmg}
	var stopped := dmg * block_of(held)
	var cost := stopped * c.block_stamina
	if victim.vitals == null or victim.net_stamina >= cost:
		if victim.vitals != null:
			victim.vitals.spend(cost)
		return {"result": Result.BLOCK, "dmg": dmg - stopped}
	var covered := victim.net_stamina / cost if cost > 0.0 else 1.0
	victim.vitals.spend(victim.net_stamina + 1.0)
	victim.break_guard(c.guard_break_lock)
	return {"result": Result.BREAK, "dmg": dmg - stopped * covered}

static func strike_player(victim: HazoPlayer, blow: Variant, from: Vector3, point: Vector3,
		cause: String, attacker_peer := 0, melee := true) -> int:
	var b: Dictionary = blow if blow is Dictionary else {"dmg": float(blow)}
	var dmg := float(b.get("dmg", 0.0))
	if dmg <= 0.0 or victim == null or victim.is_dead() or victim.vitals == null:
		return -1
	var c := victim.survival
	var head := is_head(victim, point)
	if head:
		dmg *= c.head_multiplier
	dmg *= triangle(str(b.get("class", "")), class_of(victim.held_id()), c)
	var r := defend(victim, dmg, from, melee, b)
	var result: int = r["result"]
	var armour := clampf(victim.inventory.armor() * float(b.get("armor_mult", 1.0)), 0.0, 0.95)
	var taken := float(r["dmg"]) * (1.0 - armour)
	_wear(victim, b, result, float(r["dmg"]), point)
	if taken > 0.0:
		victim.vitals.damage(taken, cause)
		if not victim.is_dead():
			_wound(victim, b, taken, result)
	var stagger := 0.0
	if result == Result.REVERSE and attacker_peer != 0:
		var att := Session.get_player(attacker_peer) as HazoPlayer
		if att != null and att != victim and not att.is_dead():
			var back := b.duplicate()
			back["dmg"] = dmg
			back["class"] = ""
			back["charge"] = false
			strike_player(att, back, victim.global_position, att.global_position + Vector3.UP * 1.2,
					"reversed by " + Net.display_name(victim.owner_peer), 0, false)
	if bool(b.get("charge", false)) and class_of(victim.held_id()) == "ranged" and result != Result.REVERSE:
		Net.stuck(victim.owner_peer, c.charge_stagger)
	var away := point - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else -victim.facing()
	var knock := float(b.get("knock", 0.0))
	match result:
		Result.REVERSE: knock = 0.0
		Result.BLOCK: knock *= 0.35
	if knock > 0.0:
		Net.knockback(victim.owner_peer, away * knock + Vector3.UP * knock * 0.25)
	Net.combat_fx(victim.owner_peer, attacker_peer, point, -away, result, taken, stagger, head)
	return result

static func _wear(victim: HazoPlayer, b: Dictionary, result: int, through: float, point: Vector3) -> void:
	var inv := victim.inventory
	var changed := false
	var held := victim.held_id()
	if class_of(held) == "shield" and result in [Result.BLOCK, Result.BREAK, Result.REVERSE]:
		var i := victim.held_slot
		if i >= 0 and i < inv.hotbar.size() and not inv.hotbar[i].is_empty() and inv.hotbar[i]["id"] == held:
			HazoWear.wear_out(victim, inv.hotbar, i, HazoWear.on_shield(StringName(b.get("item", "")), held), point)
			changed = true
	if through > 0.0:
		for i in range(inv.gear.size() - 1, -1, -1):
			if not inv.gear[i].is_empty():
				HazoWear.wear_out(victim, inv.gear, i, HazoWear.on_gear(inv.gear[i]["id"], through), point)
				changed = true
	if changed and Net.items != null:
		Net.items._push_inventory(victim)

static func _wound(victim: HazoPlayer, b: Dictionary, taken: float, result: int) -> void:
	var kind := str(b.get("wound", ""))
	if kind.is_empty():
		kind = "cut" if taken >= victim.survival.bleed_from else "none"
	if result == Result.BLOCK and taken < victim.survival.bleed_from:
		kind = "none"
	if kind != "none":
		victim.vitals.wound(kind)
