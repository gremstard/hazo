class_name HazoVitals
extends RefCounted

enum Status { BROKEN_LEG = 1, POISON = 2, RADIATION = 4, BLEEDING = 8, SEASICK = 16,
		DEHYDRATED = 32, DEEP_CUT = 64, EMBEDDED = 128 }
const EXHAUSTED := 1 << 8
const SHOWN := [Status.EMBEDDED, Status.DEEP_CUT, Status.BLEEDING, Status.BROKEN_LEG,
		Status.POISON, Status.RADIATION, Status.SEASICK, Status.DEHYDRATED]

var p: HazoPlayer
var cfg: SurvivalConfig
var _timers := {}
var _bleed_rate := 0.0
var _bleed_len := 1.0
var _since_spend := 99.0
var since_hurt := 0.0
var god := false
var impact_damage := true
var frozen := false

func _init(player: HazoPlayer, config: SurvivalConfig) -> void:
	p = player
	cfg = config

func tick(delta: float) -> void:
	if p.is_dead() or frozen:
		return
	if god:
		p.net_health = cfg.max_health
		p.net_food = maxf(p.net_food, 100.0)
		p.net_water = maxf(p.net_water, 100.0)
		p.net_stamina = cfg.max_stamina
		p.net_air = cfg.max_air
		p.net_status = 0
		_timers.clear()
		return
	since_hurt += delta
	_tick_stamina(delta)
	_tick_needs(delta)
	_tick_pollution(delta)
	_tick_statuses(delta)
	_tick_air(delta)

func _moving_gear() -> int:
	if p.state not in [HazoPlayer.State.GROUNDED, HazoPlayer.State.SWIMMING] or p._prev_speed < 0.5:
		return -1
	return p.gear

func _tick_stamina(delta: float) -> void:
	var cost := 0.0
	match _moving_gear():
		HazoPlayer.Gear.JOG: cost = cfg.cost_jog
		HazoPlayer.Gear.RUN: cost = cfg.cost_run
		HazoPlayer.Gear.SPRINT: cost = cfg.cost_sprint
	if cost > 0.0:
		spend(cost * delta)
	else:
		_since_spend += delta
		if _since_spend >= cfg.regen_delay and p.net_stamina < cfg.max_stamina:
			var rate := cfg.regen_stamina * stamina_regen_factor(p.net_food, cfg)
			p.net_stamina = minf(cfg.max_stamina, p.net_stamina + rate * delta)
	if p.net_status & EXHAUSTED and p.net_stamina >= cfg.exhausted_until:
		p.net_status &= ~EXHAUSTED

func _tick_needs(delta: float) -> void:
	var activity := 1.0
	match _moving_gear():
		HazoPlayer.Gear.JOG: activity = cfg.drain_jog
		HazoPlayer.Gear.RUN: activity = cfg.drain_run
		HazoPlayer.Gear.SPRINT: activity = cfg.drain_sprint
	p.net_food = maxf(0.0, p.net_food - cfg.food_per_second * activity * delta)
	p.net_water = maxf(0.0, p.net_water - cfg.water_per_second * activity * delta)
	if has(Status.SEASICK):
		p.net_food = maxf(0.0, p.net_food - cfg.seasick_food_drain * delta)
	if has(Status.DEHYDRATED):
		p.net_water = maxf(0.0, p.net_water - cfg.dehydrated_water_drain * delta)

	var hurt := 0.0
	var cause := ""
	if p.net_water <= 0.0:
		hurt += cfg.thirst_damage
		cause = "thirst"
	if p.net_food <= 0.0:
		hurt += cfg.starving_damage
		cause = "starved" if cause.is_empty() else cause
	if has(Status.POISON):
		hurt += cfg.poison_damage
		cause = "poison"
	if has(Status.RADIATION):
		hurt += cfg.radiation_damage * _rad_level
		cause = "radiation"
	if has(Status.BROKEN_LEG):
		hurt += cfg.broken_leg_drain
		cause = "broken leg"
	if has(Status.BLEEDING):
		var length := _bleed_len if _bleed_rate > 0.0 else cfg.bleed_seconds
		var left := float(_timers.get(Status.BLEEDING, 0.0)) / maxf(length, 0.001)
		hurt += (_bleed_rate if _bleed_rate > 0.0 else cfg.bleed_damage) * clampf(left, 0.0, 1.0)
		cause = "bled out"
	if has(Status.DEEP_CUT):
		var left2 := float(_timers.get(Status.DEEP_CUT, 0.0)) / maxf(cfg.deep_bleed_seconds, 0.001)
		hurt += cfg.deep_bleed_damage * clampf(left2, 0.0, 1.0)
		cause = "bled out"
	var stuck := has(Status.EMBEDDED)
	if stuck:
		hurt += cfg.embedded_bleed * float(maxi(1, p.net_embedded.size()))
		cause = "bled out"
	if hurt > 0.0 or stuck:
		if hurt > 0.0:
			damage(hurt * delta, cause)
	elif since_hurt >= cfg.heal_delay:
		p.net_health = minf(cfg.max_health,
				p.net_health + cfg.regen_per_second * heal_factor(p.net_water, cfg) * delta)

static func heal_factor(water: float, c: SurvivalConfig) -> float:
	return clampf(inverse_lerp(c.regen_water_low, c.regen_water_full, water), 0.0, 1.0)

static func stamina_regen_factor(food: float, c: SurvivalConfig) -> float:
	return lerpf(c.tired_regen_factor, 1.0, clampf(food / maxf(c.stamina_food_full, 0.001), 0.0, 1.0))

func _tick_air(delta: float) -> void:
	if p.eyes_under_water():
		p.net_air = maxf(0.0, p.net_air - cfg.max_air / maxf(cfg.air_seconds, 0.1) * delta)
		if p.net_air <= 0.0:
			damage(cfg.drown_damage * delta, "drowned")
	elif p.net_air < cfg.max_air:
		p.net_air = minf(cfg.max_air, p.net_air + cfg.max_air / maxf(cfg.air_refill_seconds, 0.1) * delta)

func _tick_statuses(delta: float) -> void:
	for bit in _timers.keys():
		_timers[bit] = float(_timers[bit]) - delta
		if float(_timers[bit]) <= 0.0:
			clear_status(bit)

static func action_cost(act: Dictionary, c: SurvivalConfig) -> float:
	if act.has("st"):
		return float(act["st"])
	match str(act.get("act", "")):
		"hit": return c.cost_hit
		"swing": return c.cost_swing
		"jab": return c.cost_jab
		"swipe": return c.cost_swipe
		"throw": return c.cost_throw
		"spark": return c.cost_spark
		"overhead": return c.cost_overhead
	return 0.0

static func can_exert(player: HazoPlayer) -> bool:
	return player.net_stamina > 0.0 and not (player.net_status & EXHAUSTED)

func spend(amount: float) -> void:
	_since_spend = 0.0
	p.net_stamina = maxf(0.0, p.net_stamina - amount)
	if p.net_stamina <= 0.0:
		p.net_status |= EXHAUSTED

func damage(amount: float, cause: String) -> void:
	if amount <= 0.0 or p.is_dead() or p.is_protected() or god:
		return
	since_hurt = 0.0
	if p.net_health - amount <= 0.0:
		p.die(cause)
	else:
		p.net_health -= amount

func impact(before: Vector3, after: Vector3) -> void:
	if not impact_damage:
		return
	var d := before - after
	var vertical := absf(d.y)
	var horizontal := Vector2(d.x, d.z).length()
	if vertical < cfg.vertical_safe and horizontal < cfg.horizontal_safe:
		return
	var world := p.get_tree().current_scene as HazoWorld
	if world != null and world.biomes != null \
			and p.global_position.y < world.biomes.sea_level - cfg.water_cushion_depth:
		return
	var v_hurt := _curve(vertical, cfg.vertical_safe, cfg.vertical_lethal)
	var h_hurt := _curve(horizontal, cfg.horizontal_safe, cfg.horizontal_lethal)
	if v_hurt + h_hurt < 0.5:
		return
	if d.y < 0.0 and v_hurt >= cfg.broken_leg_damage and not p.is_protected():
		add_status(Status.BROKEN_LEG, cfg.broken_leg_seconds)
	if v_hurt + h_hurt >= cfg.bleed_from and not p.is_protected():
		wound("cut")
	damage(v_hurt + h_hurt, "fell" if v_hurt >= h_hurt else "crashed")

func _curve(dv: float, safe: float, lethal: float) -> float:
	if dv <= safe:
		return 0.0
	return cfg.max_health * pow((dv - safe) / (lethal - safe), cfg.impact_exponent)

func has(bit: int) -> bool:
	return p.net_status & bit != 0

func wound(kind: String) -> void:
	if p.is_protected() or p.is_dead():
		return
	match kind:
		"cut": _bleed(cfg.bleed_damage, cfg.bleed_seconds)
		"medium": _bleed(cfg.medium_bleed_damage, cfg.medium_bleed_seconds)
		"deep": add_status(Status.DEEP_CUT, cfg.deep_bleed_seconds)

func _bleed(rate: float, seconds: float) -> void:
	if not has(Status.BLEEDING) or rate >= _bleed_rate:
		_bleed_rate = rate
		_bleed_len = seconds
	add_status(Status.BLEEDING, _bleed_len)

func add_status(bit: int, seconds: float) -> void:
	p.net_status |= bit
	_timers[bit] = maxf(float(_timers.get(bit, 0.0)), seconds)

func clear_status(bit: int) -> void:
	p.net_status &= ~bit
	_timers.erase(bit)
	if bit == Status.RADIATION:
		_rad_level = 1.0

var _rad_level := 1.0
var _pollute_tick := 0.0

func _tick_pollution(delta: float) -> void:
	_pollute_tick -= delta
	if _pollute_tick > 0.0:
		return
	_pollute_tick = 1.0
	var w := HazoWorld.current
	if w == null or w.biomes == null or w.biomes.roads == null:
		return
	var k := w.biomes.roads.pollution_at(p.global_position.x, p.global_position.z)
	if k <= 0.0:
		return
	_rad_level = maxf(_rad_level, k) if has(Status.RADIATION) else k
	add_status(Status.RADIATION, RADIATION_LINGER)

const RADIATION_LINGER := 4.0

func reset(respawn: bool) -> void:
	_timers.clear()
	_since_spend = 99.0
	_bleed_rate = 0.0
	p.net_embedded = []
	p.net_status = 0
	p.net_health = cfg.max_health
	p.net_stamina = cfg.max_stamina
	p.net_air = cfg.max_air
	p.net_food = cfg.respawn_food if respawn else 100.0
	p.net_water = cfg.respawn_water if respawn else 100.0
