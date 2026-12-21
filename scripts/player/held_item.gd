class_name HazoHeld
extends Node3D

const STRIKE_AT := 0.12

var player: HazoPlayer
var _click_at := -10.0
var _guard_at := -20.0
var _reversed_at := -10.0
var _click_was := false
var _guard_was := false
var arm: HazoArmPose

var _shown := &""
var _item: MeshInstance3D
var _trail: HazoSwingTrail
var _ready_at := 0.0
var _armed := {true: false, false: false}
var _turn_rate := 0.0
var _last_yaw := 0.0
const TURNING := 0.8
var _drawing := false
var _draw_primary := true
var _draw_t := 0.0
var _gun_up := false

func _ready() -> void:
	_item = MeshInstance3D.new()
	_item.name = "InHand"
	_item.top_level = true
	_item.visible = false
	add_child(_item)
	_trail = HazoSwingTrail.new()
	_trail.name = "SwingTrail"
	_trail.follow = _item
	add_child(_trail)
	if player.skeleton != null:
		arm = HazoArmPose.new()
		arm.name = "ArmPose"
		arm.player = player
		arm.item = _item
		player.skeleton.add_child(arm)

func _process(delta: float) -> void:
	var id := player.held_id()
	if player.is_dead():
		id = &""
	if id != _shown:
		_show(id)
	if arm != null:
		arm.guard = player.guarding and not player.is_dead()
		var gun := HazoGuns.is_gun(id) and not player.guarding
		if gun != _gun_up:
			_gun_up = gun
			arm.gun = gun
	if player.is_local():
		_local(delta)

func _show(id: StringName) -> void:
	_shown = id
	if HazoGuns.is_gun(id) and player.is_local():
		_ready_at = maxf(_ready_at, Time.get_ticks_msec() / 1000.0 + float(HazoGuns.gun(id).get("draw", 0.0)))
	var look := HazoItems.look(id) if id != &"" else {}
	_item.mesh = null
	if arm != null:
		arm.holding = not look.is_empty()
	if not look.is_empty():
		_item.mesh = look["mesh"]
		var sc := float(look["scale"])
		var ab: AABB = look["aabb"]
		var grip := float(HazoItems.def(id).get("grip", 0.0))
		if arm != null:
			arm.item_scale = sc
			arm.item_offset = -ab.get_center() * sc + Vector3.UP * grip
			arm.long = HazoItems.kind(id) == HazoItems.Kind.WEAPON \
					or float(HazoItems.def(id).get("size", 0.3)) >= HazoArmPose.LONG_ITEM
	if HazoBuilding.current != null and HazoItems.kind(id) != HazoItems.Kind.PLACEABLE:
		HazoBuilding.current.show_ghost({})

func _local(delta: float) -> void:
	var yaw := player._yaw
	if delta > 0.0:
		var rate := wrapf(yaw - _last_yaw, -PI, PI) / delta
		_turn_rate = lerpf(_turn_rate, rate, 1.0 - exp(-12.0 * delta))
	_last_yaw = yaw
	_tick_draw(delta)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var free := captured and not Chat.typing and not player.is_dead()
	_tick_aim(delta, free)
	for primary in [true, false]:
		var action := &"use_primary" if primary else &"use_secondary"
		var down := Input.is_action_pressed(action)
		if not captured or not down:
			_armed[primary] = captured and not down
	var building := HazoBuilding.current
	var id := _shown
	var placeable := HazoItems.kind(id) == HazoItems.Kind.PLACEABLE
	if building != null and placeable:
		var cam := get_viewport().get_camera_3d()
		building.show_ghost(building.aim_spec(id, cam, player) if free and cam != null else {})
	if building != null and building.linker != null:
		building.linker.update(id, get_viewport().get_camera_3d(), player, free)
	_watch_reverse()
	if not free:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _ready_at:
		return
	if player.guarding:
		return
	if Input.is_action_just_pressed(&"reload") and HazoGuns.is_gun(id):
		_gun(false, HazoGuns.RELOAD_ACT, "reload", now)
		return
	for primary in [true, false]:
		var action := &"use_primary" if primary else &"use_secondary"
		if not _armed[primary] or not Input.is_action_pressed(action):
			continue
		var act := HazoUse.crawl_act(id, HazoItems.action(id, primary), player.is_crawling())
		if act.is_empty():
			continue
		var kind := str(act["act"])
		if HazoVitals.action_cost(act, player.survival) > 0.0 and not HazoVitals.can_exert(player):
			continue
		if kind in ["place", "rotate", "open_sack", "link", "unlink"]:
			_armed[primary] = false
		if kind == "aim":
			continue
		if kind == "fire":
			_gun(primary, act, kind, now)
			return
		if kind == "load_mag":
			_load_mag(primary, now)
			return
		if kind == "draw":
			if _ammo(act) > 0 and not _drawing:
				_drawing = true
				_draw_primary = primary
				_draw_t = 0.0
				if arm != null:
					arm.aim = true
				_play("draw")
			return
		_ready_at = now + float(act.get("cd", 0.5))
		_do(primary, act, kind)
		return

func _gun(primary: bool, act: Dictionary, kind: String, now: float) -> void:
	var i := player.held_slot
	var s: Dictionary = player.inventory.hotbar[i] if i >= 0 and i < player.inventory.hotbar.size() else {}
	if s.is_empty() or not HazoGuns.is_gun(s["id"]):
		return
	var g := HazoGuns.gun(s["id"])
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var dir := -cam.global_transform.basis.z
	var muzzle := cam.global_position + dir * 0.6
	if kind == "reload":
		var t := HazoGuns.reload_time(player.inventory, s)
		if t <= 0.0:
			return
		_ready_at = now + t
		_play("reload")
		Net.use.show_gun(muzzle, dir, "reload_" + str(s["id"]))
		Net.use_item(primary, cam.global_position, dir, {}, {"reload": true})
		return
	if not HazoGuns.ready_to_fire(s):
		_armed[primary] = false
		_ready_at = now + 0.25
		Net.use.show_gun(muzzle, dir, "dry")
		Net.use_item(primary, cam.global_position, dir, {}, {})
		return
	_ready_at = now + float(act.get("cd", 0.2))
	if bool(act.get("semi", false)):
		_armed[primary] = false
	var per := HazoGuns.per_shot_now(s)
	if not multiplayer.is_server():
		HazoGuns.spend(s, per)
	Net.use.show_gun(muzzle, dir, str(s["id"]))
	Net.use_item(primary, cam.global_position, dir, {}, {"aim": aiming()})
	_play("shoot")
	_kick(act)
	if bool(g.get("burst", false)):
		for k in range(1, per):
			get_tree().create_timer(float(act.get("burst_gap", 0.07)) * k).timeout.connect(func():
				if is_instance_valid(player) and not player.is_dead():
					_kick(act))

func _load_mag(primary: bool, now: float) -> void:
	_armed[primary] = false
	var i := player.held_slot
	var s: Dictionary = player.inventory.hotbar[i] if i >= 0 and i < player.inventory.hotbar.size() else {}
	if s.is_empty() or not HazoGuns.is_mag(s["id"]):
		return
	var t := HazoGuns.load_time(player.inventory, s)
	var cam := get_viewport().get_camera_3d()
	if t <= 0.0 or cam == null:
		return
	var dir := -cam.global_transform.basis.z
	_ready_at = now + t
	_play("reload")
	Net.use.show_gun(cam.global_position + dir * 0.5, dir, "reload_sprayer")
	Net.use_item(primary, cam.global_position, dir, {}, {})

func _kick(act: Dictionary) -> void:
	var aimed := aiming()
	var sway := float(act.get("sway", 0.5)) * (HazoGuns.AIM_SWAY if aimed else 1.0)
	var kick := float(act.get("kick", 1.0)) * (HazoGuns.AIM_KICK if aimed else 1.0)
	player.camera_kick(Vector2(kick * randf_range(0.8, 1.2), randf_range(-sway, sway)))

const AIM_FOV := 0.72
var _aim := 0.0
var _aim_fov := AIM_FOV

func aiming() -> bool:
	return _aim > 0.5

func _tick_aim(delta: float, free: bool) -> void:
	var want := free and HazoGuns.is_gun(_shown) and not player.guarding \
			and Input.is_action_pressed(&"use_secondary")
	var was := _aim
	_aim = move_toward(_aim, 1.0 if want else 0.0, delta * 7.0)
	if arm != null:
		arm.gun_aim = smoothstep(0.0, 1.0, _aim)
	if is_equal_approx(was, _aim) and (_aim == 0.0 or _aim == 1.0):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not cam.has_meta(&"hazo_fov"):
		cam.set_meta(&"hazo_fov", cam.fov)
	var base := float(cam.get_meta(&"hazo_fov"))
	_aim_fov = float(HazoGuns.gun(_shown).get("aim_fov", _aim_fov if _aim > 0.0 and not HazoGuns.is_gun(_shown) else AIM_FOV))
	cam.fov = lerpf(base, base * _aim_fov, smoothstep(0.0, 1.0, _aim))

func _watch_reverse() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var inv := HazoInventoryHud.current
	var open := Chat.typing or player.is_dead() or (inv != null and inv.open)
	var click := Input.is_action_pressed(&"use_primary") and not open
	var guard := Input.is_action_pressed(&"block") and not open
	var pressed := false
	if click and not _click_was:
		_click_at = now
		pressed = true
	if guard and not _guard_was:
		_guard_at = now
		pressed = true
	_click_was = click
	_guard_was = guard
	if pressed and absf(_click_at - _guard_at) <= HazoCombat.REVERSE_PAIR and now - _reversed_at > 0.5 \
			and HazoCombat.block_of(_shown) > 0.0 and not player.is_crawling():
		_reversed_at = now
		Net.reverse()

func _do(primary: bool, act: Dictionary, kind: String) -> void:
	match kind:
		"place":
			var b := HazoBuilding.current
			if b != null and not b.ghost_spec.is_empty() and b.ghost_spec.get("ok", false):
				var spec := b.ghost_spec.duplicate()
				spec.erase("ok")
				Net.place(spec)
				_play("place")
			return
		"rotate":
			if HazoBuilding.current != null:
				HazoBuilding.current.rotate_steps += 1
			return
		"link", "unlink":
			var b := HazoBuilding.current
			if b != null and b.linker != null:
				if kind == "link":
					b.linker.click(player)
				else:
					b.linker.back(player)
				_play("place")
			return
		"open_sack":
			if HazoInventoryHud.current != null:
				HazoInventoryHud.current.open_sack_in_hand(player.held_slot)
			return
	var turn := 0
	if kind in ["swing", "swipe"] and absf(_turn_rate) > TURNING:
		turn = 1 if _turn_rate > 0.0 else -1
	_play(kind + ("_r" if turn < 0 else ""))
	var id := player.held_id()
	if kind in HazoCombat.MELEE and not str(HazoItems.def(id).get("class", "")).is_empty():
		var look := HazoItems.look(id)
		var sc := float(look.get("scale", 1.0))
		_trail.start(float(HazoItems.def(id).get("grip", 0.0)) / maxf(sc, 0.001))
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var wait := STRIKE_AT if kind in HazoCombat.MELEE else 0.05
	get_tree().create_timer(wait).timeout.connect(func():
		if not is_instance_valid(player) or player.is_dead():
			return
		var c := get_viewport().get_camera_3d()
		if c == null:
			return
		var origin := c.global_position
		var dir := -c.global_transform.basis.z
		var claim := {}
		if Net.use != null and kind in HazoCombat.MELEE:
			claim = Net.use.local_claim(origin, dir, float(act.get("reach", 2.3)), [player.get_rid()])
		Net.use_item(primary, origin, dir, claim, {"turn": turn}))

func _tick_draw(delta: float) -> void:
	if not _drawing:
		return
	var act := HazoItems.action(_shown, _draw_primary)
	var action := &"use_primary" if _draw_primary else &"use_secondary"
	var now := Time.get_ticks_msec() / 1000.0
	if str(act.get("act", "")) != "draw" or player.is_dead() or player.guarding or player.is_crawling() \
			or now < _ready_at:
		_end_draw()
		return
	_draw_t += delta
	if Input.is_action_pressed(action):
		return
	var draw := clampf(_draw_t / maxf(float(act.get("draw_time", 0.8)), 0.05), 0.0, 1.0)
	var tired := HazoVitals.action_cost(act, player.survival) > 0.0 and not HazoVitals.can_exert(player)
	_end_draw(not tired)
	if tired:
		return
	_ready_at = now + float(act.get("cd", 0.5))
	_play("loose")
	var c := get_viewport().get_camera_3d()
	if c != null:
		Net.use_item(_draw_primary, c.global_position, -c.global_transform.basis.z, {},
				{"draw": draw})

func _end_draw(shot := false) -> void:
	_drawing = false
	if arm != null:
		arm.aim = false
	if not shot:
		_play("lower")

func _ammo(act: Dictionary) -> int:
	var ammo: Variant = act.get("ammo", "")
	var ids: Array = ammo if ammo is Array else [StringName(str(ammo))]
	var n := 0
	for sl in player.inventory.hotbar + player.inventory.bag:
		if not sl.is_empty() and ids.has(sl["id"]):
			n += int(sl["n"])
	return n

func draw_amount() -> float:
	if not _drawing:
		return 0.0
	var act := HazoItems.action(_shown, _draw_primary)
	return clampf(_draw_t / maxf(float(act.get("draw_time", 0.8)), 0.05), 0.0, 1.0)

func stagger(seconds: float) -> void:
	_ready_at = maxf(_ready_at, Time.get_ticks_msec() / 1000.0 + seconds)

func _play(kind: String) -> void:
	if arm != null:
		arm.play(kind)
	Net.arm_anim(kind)
