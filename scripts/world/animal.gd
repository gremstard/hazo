class_name HazoAnimal
extends Node3D

enum Anim { IDLE, WALK, RUN, EAT, ATTACK, HIT, DEAD }
enum Mind { IDLE, WANDER, EAT, FLEE, CHASE, WINDUP, RECOVER }

const ANGER_FOR := 25.0
const GIVE_UP := 2.2
const ROAM := 25.0
const WINDUP := 0.45
const REEL := 1.3
const SMOOTH := 10.0
const DRAW := 230.0
const FLY_UP := 7.0
const CLIMB := 4.0
const SETTLE := 1.6
const MIN_BOX := 0.3

var id := 0
var species := &""
var manager: HazoAnimals
var pos := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var anim: int = Anim.IDLE
var home := Vector3.ZERO
var seen_at := 0.0
var hp := 1.0
var dead := false
var dead_for := 0.0
var mind: int = Mind.IDLE
var _timer := 0.0
var _goal := Vector3.ZERO
var _anger_peer := 0
var _anger_until := 0.0
var _flee_from := Vector3.ZERO
var _flee_until := 0.0
var _cooldown := 0.0
var _rng := RandomNumberGenerator.new()
var alt := 0.0
var _box: AABB
var _body: StaticBody3D
var _model: Node3D
var _ap: AnimationPlayer
var _anims := {}
var _shown := -1
var _hold_until := 0.0

func def() -> Dictionary:
	return HazoAnimals.SPECIES[species]

func is_sea() -> bool:
	return def().has("sea")

func kind() -> int:
	return int(def()["kind"])

func title() -> String:
	return "a " + str(species).trim_suffix("1").trim_suffix("2").trim_suffix("3").replace("_", " ")

func _ready() -> void:
	add_to_group(HazoUse.TARGET_GROUP)
	_rng.randomize()
	var inf := HazoAnimals.info(species)
	hp = float(def()["hp"])
	_box = inf["box"]
	_anims = inf["anims"]
	_timer = _rng.randf_range(0.5, 4.0)
	_body = StaticBody3D.new()
	_body.collision_layer = HazoAnimals.LAYER
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (_box.size * Vector3(0.75, 0.8, 0.9)).max(Vector3.ONE * MIN_BOX)
	shape.shape = bs
	shape.position = _box.get_center()
	_body.add_child(shape)
	add_child(_body)
	if Net.dedicated:
		return
	_model = Node3D.new()
	_model.rotation.y = PI
	_model.scale = Vector3.ONE * float(inf["scale"])
	add_child(_model)
	var m := (inf["scene"] as PackedScene).instantiate()
	_model.add_child(m)
	HazoPlayer.toon_model(m, true)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_ap = aps[0] as AnimationPlayer
	rotation.y = yaw
	set_anim(anim)

func set_anim(a: int) -> void:
	anim = a

func _process(delta: float) -> void:
	var k := 1.0 - exp(-SMOOTH * delta)
	global_position = global_position.lerp(pos, k)
	rotation.y = lerp_angle(rotation.y, yaw, k)
	if _model == null:
		return
	var cam := get_viewport().get_camera_3d()
	var far := cam != null and cam.global_position.distance_to(global_position) > DRAW
	_model.visible = not far
	if _ap == null:
		return
	_ap.active = not far
	if far:
		return
	var now := HazoCombat.now()
	if anim != _shown and now >= _hold_until:
		_play(anim)
	var d := def()
	match _shown:
		Anim.WALK:
			_ap.speed_scale = clampf(speed / float(d["walk"]), 0.5, 1.8)
		Anim.RUN:
			_ap.speed_scale = clampf(speed / (float(d["run"]) * 0.8), 0.6, 1.6)
		_:
			_ap.speed_scale = 1.0
	if is_sea():
		_ap.speed_scale = clampf(0.6 + speed / float(d["walk"]) * 0.5, 0.6, 2.5) if anim != Anim.DEAD else 0.0

func _play(a: int) -> void:
	_shown = a
	var role := ["idle", "walk", "run", "eat", "attack", "hit", "dead"][a] as String
	if is_sea():
		role = "swim"
		if a == Anim.DEAD and _model != null:
			create_tween().tween_property(_model, "rotation:z", PI, 1.2)
	elif a == Anim.DEAD and not _anims.has("dead") and _model != null:
		_ap.pause()
		create_tween().tween_property(_model, "rotation:z", PI * 0.5, 0.4)
		return
	var n: String = _anims.get(role, _anims.get("idle", _anims.get("swim", "")))
	if n.is_empty():
		return
	var anim_res := _ap.get_animation(n)
	if anim_res != null:
		anim_res.loop_mode = Animation.LOOP_NONE if a in [Anim.ATTACK, Anim.HIT, Anim.DEAD] \
				else Animation.LOOP_LINEAR
	_ap.play(n, 0.2)
	if a == Anim.ATTACK:
		_hold_until = HazoCombat.now() + 0.7

func hazo_hit(info: Dictionary) -> void:
	if dead:
		harvest(info)
		return
	take(float(info.get("dmg", 0.0)), int(info.get("peer", 0)))

var loot := {}
var _loot_total := 0

func stripped() -> bool:
	return dead and loot.is_empty()

func harvest(info: Dictionary) -> void:
	if loot.is_empty() or not str(info.get("act", "")) in HazoCombat.MELEE:
		return
	var p := Session.get_player(int(info.get("peer", 0))) as HazoPlayer
	if p == null or Net.use == null:
		return
	var n := ceili(_loot_total / 5.0)
	var got := {}
	while n > 0 and not loot.is_empty():
		for id in loot.keys():
			if n <= 0:
				break
			got[id] = int(got.get(id, 0)) + 1
			loot[id] = int(loot[id]) - 1
			if int(loot[id]) <= 0:
				loot.erase(id)
			n -= 1
	for id in got:
		Net.use.give_item(p, id, int(got[id]))

func take(dmg: float, peer: int) -> void:
	hp -= dmg
	if hp <= 0.0:
		_die()
		return
	var now := HazoCombat.now()
	if kind() in [HazoAnimals.Kind.PASSIVE, HazoAnimals.Kind.NEUTRAL_PASSIVE]:
		var p := Session.get_player(peer) as Node3D if peer != 0 else null
		_flee(p.global_position if p != null else pos - _forward(), 8.0)
	elif peer != 0:
		_anger_peer = peer
		_anger_until = now + ANGER_FOR

func _die() -> void:
	dead = true
	hp = 0.0
	speed = 0.0
	anim = Anim.DEAD
	loot = (def().get("drops", {}) as Dictionary).duplicate()
	_loot_total = 0
	for id in loot:
		_loot_total += int(loot[id])

func hazo_hit_fx(_info: Dictionary) -> void:
	if _ap == null or anim == Anim.DEAD or not _anims.has("hit"):
		return
	_play(Anim.HIT)
	_hold_until = HazoCombat.now() + 0.4
	_shown = -1

func hazo_hit_sound() -> String:
	return "flesh"

func hazo_hit_kind() -> String:
	return "flesh"

func hazo_is_head(point: Vector3) -> bool:
	var local := global_transform.affine_inverse() * point
	return local.z < _box.position.z + _box.size.z * 0.3 \
			and (is_sea() or local.y > _box.position.y + _box.size.y * 0.4)

func _forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

func _flee(from: Vector3, seconds: float) -> void:
	_flee_from = from
	_flee_until = maxf(_flee_until, HazoCombat.now() + seconds)

func _reachable(p: HazoPlayer) -> bool:
	var b := manager.biomes
	var wet := p.net_state == HazoPlayer.State.SWIMMING or p.global_position.y < b.sea_level - 0.6
	return wet if is_sea() else not wet

func server_tick(dt: float, players: Array[HazoPlayer]) -> void:
	if dead:
		dead_for += dt
		speed = 0.0
		if alt > 0.0:
			alt = maxf(alt - 9.0 * dt, 0.0)
			pos.y = _ground(pos, manager.biomes.height(pos.x, pos.z)) + alt
		return
	var d := def()
	var now := HazoCombat.now()
	_timer -= dt
	_cooldown -= dt
	var near: HazoPlayer = null
	var near_d := INF
	for p in players:
		if p.is_dead() or p.net_protect_for > 0.0 or not _reachable(p):
			continue
		var dd := pos.distance_to(p.global_position)
		if dd < near_d:
			near = p
			near_d = dd
	var sight := float(d["sight"])
	var notices := near != null and near_d < sight * (0.5 if near.net_crouching else 1.0)
	match kind():
		HazoAnimals.Kind.PASSIVE:
			if notices:
				_flee(near.global_position, 3.0)
		HazoAnimals.Kind.AGGRESSIVE:
			if notices:
				_anger_peer = near.owner_peer
				_anger_until = now + 6.0
		HazoAnimals.Kind.HUNTER:
			if near != null and near_d < float(d.get("sense", sight)):
				_anger_peer = near.owner_peer
				_anger_until = now + 6.0
	var target := _target(players, now)
	var dir := Vector3.ZERO
	var want := 0.0
	if mind == Mind.WINDUP:
		if target == null:
			mind = Mind.RECOVER
			_timer = 0.3
		else:
			dir = target.global_position - pos
			if _timer <= 0.0:
				_strike(target)
	elif mind == Mind.RECOVER:
		if _timer <= 0.0:
			mind = Mind.IDLE
	elif target != null:
		mind = Mind.CHASE
		dir = target.global_position - pos
		var flat := dir if is_sea() else Vector3(dir.x, 0, dir.z)
		if flat.length() <= _reach() and _cooldown <= 0.0:
			mind = Mind.WINDUP
			_timer = WINDUP
		elif flat.length() > _reach() * 0.8:
			want = float(d["run"])
	elif now < _flee_until:
		mind = Mind.FLEE
		dir = pos - _flee_from
		want = float(d["run"])
	else:
		if mind in [Mind.CHASE, Mind.FLEE]:
			mind = Mind.IDLE
			_timer = _rng.randf_range(1.0, 3.0)
		_wander(dt)
		if mind == Mind.WANDER:
			dir = _goal - pos
			want = float(d["walk"])
	if d.get("flies", false):
		_fly(dt, mind == Mind.FLEE)
		if alt > 0.3 and mind != Mind.FLEE:
			dir = _forward()
			want = float(d["run"]) * 0.6
	_move(dt, dir, want)
	if alt > 0.3:
		anim = Anim.RUN
	elif mind == Mind.WINDUP:
		anim = Anim.ATTACK
	elif speed > float(d["walk"]) * 1.6:
		anim = Anim.RUN
	elif speed > 0.2:
		anim = Anim.WALK
	elif mind == Mind.EAT:
		anim = Anim.EAT
	else:
		anim = Anim.IDLE

func _target(players: Array[HazoPlayer], now: float) -> HazoPlayer:
	if _anger_peer == 0 or now > _anger_until \
			or kind() in [HazoAnimals.Kind.PASSIVE, HazoAnimals.Kind.NEUTRAL_PASSIVE]:
		return null
	var d := def()
	for p in players:
		if p.owner_peer != _anger_peer:
			continue
		var range_ := float(d.get("sense", d["sight"])) * GIVE_UP
		if p.is_dead() or p.net_protect_for > 0.0 or not _reachable(p) \
				or pos.distance_to(p.global_position) > maxf(range_, 30.0):
			break
		return p
	_anger_peer = 0
	return null

func _reach() -> float:
	return -_box.position.z + float(def().get("reach", 1.0)) + 0.3

func _wander(_dt: float) -> void:
	if mind == Mind.WANDER:
		if Vector2(_goal.x - pos.x, _goal.z - pos.z).length() < 1.5 or _timer <= 0.0:
			var grazes := not is_sea() and kind() != HazoAnimals.Kind.HUNTER and _rng.randf() < 0.5
			mind = Mind.EAT if grazes else Mind.IDLE
			_timer = _rng.randf_range(3.0, 9.0)
		return
	if _timer > 0.0:
		return
	var b := manager.biomes
	var r := ROAM * (2.0 if kind() == HazoAnimals.Kind.HUNTER else 1.0)
	var ang := _rng.randf() * TAU
	_goal = home + Vector3(sin(ang), 0, cos(ang)) * _rng.randf_range(4.0, r)
	if is_sea():
		var floor_y := b.height(_goal.x, _goal.z)
		_goal.y = lerpf(floor_y + 0.8, b.sea_level - 0.8, _rng.randf())
	mind = Mind.WANDER
	_timer = 25.0

func _fly(dt: float, fleeing: bool) -> void:
	var b := manager.biomes
	var over_water := b.height(pos.x, pos.z) < b.sea_level + 0.4
	if fleeing or over_water:
		alt = minf(alt + CLIMB * dt, FLY_UP)
	else:
		alt = maxf(alt - SETTLE * dt, 0.0)

func _move(dt: float, dir: Vector3, want: float) -> void:
	var d := def()
	speed = move_toward(speed, want, (14.0 if want > speed else 10.0) * dt)
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() > 0.05:
		var to := atan2(-flat.x, -flat.z)
		var rate := (5.0 if want > float(d["walk"]) * 1.5 else 2.5) * dt
		yaw = rotate_toward(yaw, to, rate)
	if speed < 0.01:
		return
	var step := speed * dt
	for turn in [0.0, 0.7, -0.7, 1.5, -1.5, 2.4, -2.4]:
		var f := Vector3(-sin(yaw + turn), 0, -cos(yaw + turn))
		var next := pos + f * step
		var y := _place(next, dir)
		if is_nan(y):
			continue
		next.y = y
		pos = next
		yaw = wrapf(yaw + turn, -PI, PI)
		return
	speed = 0.0
	if mind == Mind.WANDER:
		mind = Mind.IDLE
		_timer = 1.0

func _place(at: Vector3, dir: Vector3) -> float:
	var b := manager.biomes
	if not manager.inside_map(at.x, at.z):
		return NAN
	var ground := b.height(at.x, at.z)
	if alt > 0.3:
		return maxf(_ground(at, ground), b.sea_level) + alt
	if is_sea():
		if b.sea_level - ground < float(def()["depth"]) * 0.6:
			return NAN
		var y_to := at.y + dir.y if absf(dir.y) > 0.01 else _goal.y
		var y := move_toward(pos.y, y_to, 1.5 * HazoAnimals.TICK)
		return clampf(y, ground + 0.5, b.sea_level - 0.5)
	if ground < b.sea_level + 0.4:
		return NAN
	var y := _ground(at, ground)
	if absf(y - pos.y) > speed * HazoAnimals.TICK * 1.4 + 0.35:
		return NAN
	return y

func _ground(at: Vector3, field: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, maxf(pos.y, field) + 2.5, at.z),
			Vector3(at.x, minf(pos.y, field) - 6.0, at.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit["collider"] is HazoPlayer:
		return field
	return (hit["position"] as Vector3).y

func _strike(target: HazoPlayer) -> void:
	var d := def()
	mind = Mind.RECOVER
	_timer = 0.5
	_cooldown = float(d.get("cd", 1.5))
	var to := target.global_position - pos
	var flat := to if is_sea() else Vector3(to.x, 0, to.z)
	if flat.length() > _reach() + 0.6 or (not is_sea()
			and _forward().angle_to(Vector3(flat.x, 0, flat.z)) > deg_to_rad(60)):
		return
	var blow := {"dmg": float(d.get("dmg", 0.0)), "wound": str(d.get("wound", "")),
			"knock": float(d.get("knock", 0.0)), "act": "bite", "item": "", "class": "",
			"charge": false}
	var from := pos + Vector3.UP * _box.size.y * 0.5
	var point := target.global_position + Vector3.UP * (0.9 if is_sea() else 1.0) \
			- Vector3(flat.x, 0, flat.z).normalized() * 0.25
	var r := HazoCombat.strike_player(target, blow, from, point, "killed by " + title())
	if r == HazoCombat.Result.REVERSE:
		take(float(blow["dmg"]), 0)
		_timer = REEL
