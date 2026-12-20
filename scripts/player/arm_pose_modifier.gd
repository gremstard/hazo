class_name HazoArmPose
extends SkeletonModifier3D

const UPPER := 260.0
const UPPER_LONG := 245.0
const ELBOW := 85.0
const FP_SHOULDER := Vector3(-0.05, 0.12, 0.30)
const FP_UPPER := 215.0
const FP_ELBOW := 55.0
const LONG_ITEM := 0.6
const PALM := 0.075

var player: HazoPlayer
var item: MeshInstance3D
var item_offset := Vector3.ZERO
var item_scale := 1.0
var holding := false
var long := false
var guard := false
var guard_pose := Vector4(-40.0, 55.0, 30.0, 30.0)
var _guard_w := 0.0
var aim := false
var aim_pose := Vector4(-75.0, 70.0, 5.0, -10.0)
var gun := false
var _gun_w := 0.0
const GUN_UPPER := 196.0
const GUN_FORE := 182.0
const GUN_WRIST := 90.0
var gun_aim := 0.0
var gun_aim_shoulder := Vector3(-0.18, 0.13, 0.16)
var gun_aim_upper := 186.0
var gun_aim_fore := 180.0
var _aim_w := 0.0

var _weight := 0.0
var _upper := -1
var _lower := -1
var _hand := -1
var _anim := ""
var _t := 0.0
var hold_t := -1.0

const MOVES := {
	"hit": [[0.0, 0, 0, 0, 0], [0.07, -80, 15, 0, 0], [0.13, -10, 50, 0, 75], [0.42, 0, 0, 0, 0]],
	"swing": [[0.0, 0, 0, 0, 0], [0.08, -55, 60, -55, 60], [0.15, -55, 60, 45, 60], [0.45, 0, 0, 0, 0]],
	"swipe": [[0.0, 0, 0, 0, 0], [0.06, -50, 50, -45, 70], [0.13, -50, 50, 40, 70], [0.36, 0, 0, 0, 0]],
	"jab": [[0.0, 0, 0, 0, 0], [0.06, 5, 15, 0, 90], [0.13, -60, 65, 0, 90], [0.4, 0, 0, 0, 0]],
	"overhead": [[0.0, 0, 0, 0, 0], [0.08, -130, 10, 5, -10], [0.15, 5, 45, 0, 80], [0.5, 0, 0, 0, 0]],
	"parry": [[0.0, 0, 0, 0, 0], [0.05, -25, -10, 25, -20], [0.25, 0, 0, 0, 0]],
	"swing_r": [[0.0, 0, 0, 0, 0], [0.08, -55, 60, 45, 60], [0.15, -55, 60, -55, 60], [0.45, 0, 0, 0, 0]],
	"swipe_r": [[0.0, 0, 0, 0, 0], [0.06, -50, 50, 40, 70], [0.13, -50, 50, -45, 70], [0.36, 0, 0, 0, 0]],
	"stuck": [[0.0, 0, 0, 0, 0], [0.1, 35, 35, 0, 70], [1.1, 35, 35, 0, 70], [1.5, 0, 0, 0, 0]],
	"loose": [[0.0, 0, 0, 0, 0], [0.04, 8, -8, 0, 0], [0.2, 0, 0, 0, 0]],
	"shoot": [[0.0, 0, 0, 0, 0], [0.03, -12, -10, 0, 0], [0.16, 0, 0, 0, 0]],
	"reload": [[0.0, 0, 0, 0, 0], [0.2, 35, -25, 20, 30], [0.75, 35, -25, 20, 30], [1.0, 0, 0, 0, 0]],
	"blocked": [[0.0, 0, 0, 0, 0], [0.05, 15, -15, -10, 0], [0.22, 0, 0, 0, 0]],
	"recoil": [[0.0, 0, 0, 0, 0], [0.08, -70, -40, -50, -30], [0.6, 0, 0, 0, 0]],
	"throw": [[0.0, 0, 0, 0, 0], [0.1, -150, 35, 0, 90], [0.18, -60, 55, 0, 90], [0.5, 0, 0, 0, 0]],
	"eat": [[0.0, 0, 0, 0, 0], [0.15, -30, -65, 15, 0], [0.4, -30, -65, 15, 0], [0.6, 0, 0, 0, 0]],
	"place": [[0.0, 0, 0, 0, 0], [0.08, -25, 10, 0, 0], [0.3, 0, 0, 0, 0]],
	"craft": [[0.0, 0, 0, 0, 0], [0.12, -20, -10, 15, 0], [0.3, -5, 10, 15, 0], [0.5, 0, 0, 0, 0]],
	"drink": [[0.0, 0, 0, 0, 0], [0.15, -35, -60, 15, 55], [0.45, -35, -60, 15, 70], [0.65, 0, 0, 0, 0]],
	"fill": [[0.0, 0, 0, 0, 0], [0.18, 30, 25, 0, 40], [0.6, 30, 25, 0, 40], [0.85, 0, 0, 0, 0]],
	"spark": [[0.0, 0, 0, 0, 0], [0.05, -40, 20, 10, 0], [0.1, -20, 40, -10, 30], [0.3, 0, 0, 0, 0]],
}

const CLIPS := {
	"jab_long": {"clip": &"ki/attack_polearm", "strike": 0.5, "both": true, "lift": 32.0},
	"hit": {"clip": &"ki/mine_wall", "strike": 0.42, "lift": -50.0},
	"hit_down": {"clip": &"ki/mine_ground", "strike": 0.42, "lift": -45.0},
	"draw": {"clip": &"ki/bow_load", "both": true, "left_item": true, "then": "draw_hold"},
	"draw_hold": {"clip": &"ki/bow_hold", "both": true, "left_item": true, "loop": true},
	"loose": {"clip": &"ki/bow_release", "both": true, "left_item": true},
	"swing": {"clip": &"ual2/Sword_Regular_A", "strike": 0.27, "then": "swing_rec",
			"turn": Vector3(-18.6, 17.2, 77.4)},
	"swing_rec": {"clip": &"ual2/Sword_Regular_A_Rec", "turn": Vector3(-18.6, 17.2, 77.4)},
	"swing_r": {"clip": &"ual2/Sword_Regular_B", "strike": 0.25, "then": "swing_r_rec",
			"turn": Vector3(14.8, -24.2, 31.6)},
	"swing_r_rec": {"clip": &"ual2/Sword_Regular_B_Rec", "turn": Vector3(14.8, -24.2, 31.6)},
	"throw": {"clip": &"ual2/OverhandThrow", "from": 0.25, "turn": Vector3(17.1, -83.6, -8.3)},
	"chop": {"clip": &"ual2/TreeChopping", "strike": 0.18, "turn": Vector3(-2.3, 3.9, 75.4)},
	"eat": {"clip": &"ual2/Consume", "from": 0.0},
	"overhead": {"clip": &"ki/attack_2h", "from": 0.38, "both": true,
			"turn": Vector3(-3.5, 7.0, 43.0)},
}
const HIT_DOWN := -35.0
const CLIP_FADE_IN := 0.08
const CLIP_FADE_OUT := 0.2
const CLIP_TORSO := 0.6
const CLIP_HOLD_MAX := 10.0
const _TORSO := [&"Spine", &"Chest", &"UpperChest"]
const _ARM_PARTS := ["Shoulder", "UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]

var _clip := {}
var _clip_name := ""
var _clip_anim: Animation
var _clip_t := 0.0
var _clip_w := 0.0
var _clip_out := false
var _clip_held := 0.0
var _clip_tracks: Array = []
var _grip := Transform3D.IDENTITY
var _grip_ok := false
var _last_hand := Transform3D.IDENTITY

func _ready() -> void:
	active = true

func play(kind: String) -> void:
	if not _own_view():
		var clip_name := _clip_for(kind)
		if clip_name != "":
			_start_clip(clip_name)
			return
		if kind == "lower" or (kind == "loose" and _clip_name.begins_with("draw")):
			_clip_out = true
			return
		if MOVES.has(kind):
			_clip_out = true
	if MOVES.has(kind):
		_anim = kind
		_t = 0.0

func _own_view() -> bool:
	return player != null and player.is_local() and not player._third_person

func _clip_for(kind: String) -> String:
	match kind:
		"jab":
			return "jab_long" if long else ""
		"hit":
			if player._pitch < HIT_DOWN:
				return "hit_down"
			return "chop" if _chops() else "hit"
		"swing", "swipe":
			return "swing"
		"swing_r", "swipe_r":
			return "swing_r"
		"throw", "eat", "overhead":
			return kind
		"draw":
			return "draw"
		"loose":
			return "loose" if _clip_name.begins_with("draw") else ""
	return ""

func _chops() -> bool:
	var g: Dictionary = HazoItems.action(player.held_id(), true).get("gather", {})
	return int(g.get("wood", 0)) > int(g.get("stone", 0))

func _turned_grip() -> Transform3D:
	if not _clip.has("turn"):
		return _grip
	var r := Quaternion(Basis.from_euler((_clip["turn"] as Vector3) * (PI / 180.0)))
	var q := Basis(Quaternion.IDENTITY.slerp(r, smoothstep(0.0, 1.0, _clip_w)))
	var p := _grip.origin
	return Transform3D(q, p - q * p) * _grip

func dev_turn_for(body_dir: Vector3) -> Vector3:
	var sk := get_skeleton()
	var to_skel := sk.global_transform.affine_inverse() * player.global_transform
	var want := (to_skel.basis * body_dir).normalized()
	var now := (_last_hand.basis * _grip.basis).y.normalized()
	var r_skel := Basis(Quaternion(now, want))
	var r_hand := _last_hand.basis.orthonormalized().inverse() * r_skel * _last_hand.basis.orthonormalized()
	return r_hand.get_euler() * (180.0 / PI)

static func _clip_start(spec: Dictionary) -> float:
	if spec.has("from"):
		return float(spec["from"])
	return maxf(0.0, float(spec.get("strike", HazoHeld.STRIKE_AT)) - HazoHeld.STRIKE_AT)

func _start_clip(clip_name: String) -> void:
	var spec: Dictionary = CLIPS[clip_name]
	var ap := _anim_player()
	if ap == null or not ap.has_animation(spec["clip"]):
		return
	_clip = spec
	_clip_name = clip_name
	_clip_anim = ap.get_animation(spec["clip"])
	_clip_t = _clip_start(spec)
	_clip_out = false
	_clip_held = 0.0
	_anim = ""
	var sk := get_skeleton()
	_clip_tracks.clear()
	if sk == null:
		return
	for i in sk.get_bone_count():
		var bone := str(sk.get_bone_name(i))
		var w := 0.0
		if StringName(bone) in _TORSO:
			w = CLIP_TORSO
		elif bone.begins_with("Right") or (bone.begins_with("Left") and spec.get("both", false)):
			for part in _ARM_PARTS:
				if bone.contains(part):
					w = 1.0
		if w <= 0.0:
			continue
		var t := _clip_anim.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D)
		if t >= 0:
			_clip_tracks.append([i, t, w])

func _anim_player() -> AnimationPlayer:
	if player == null or player.animation_tree == null:
		return null
	return player.animation_tree.get_node_or_null(player.animation_tree.anim_player) as AnimationPlayer

func _tick_clip(sk: Skeleton3D, delta: float) -> void:
	if _clip.is_empty():
		return
	if hold_t >= 0.0:
		_clip_t = _clip_start(_clip) + hold_t
		_clip_w = 1.0
	else:
		_clip_t += delta
	var length := _clip_anim.length
	if _clip.get("loop", false):
		_clip_held += delta
		_clip_t = fposmod(_clip_t, length)
		if _clip_held > CLIP_HOLD_MAX:
			_clip_out = true
	elif _clip_t >= length:
		if _clip.has("then") and not _clip_out:
			var w := _clip_w
			_start_clip(str(_clip["then"]))
			_clip_w = w
			_tick_clip(sk, 0.0)
			return
		_clip_t = length
		_clip_out = true
	elif not _clip.has("then") and length - _clip_t < CLIP_FADE_OUT:
		_clip_out = true
	if not holding or _own_view():
		_clip_out = true
	if hold_t < 0.0:
		var goal := 0.0 if _clip_out else 1.0
		var rate := 1.0 / (CLIP_FADE_OUT if _clip_out else CLIP_FADE_IN)
		_clip_w = move_toward(_clip_w, goal, delta * rate)
	if _clip_out and _clip_w <= 0.0:
		_clip = {}
		_clip_name = ""
		return
	var k := smoothstep(0.0, 1.0, _clip_w)
	for entry in _clip_tracks:
		var bone: int = entry[0]
		var target := _clip_anim.rotation_track_interpolate(entry[1], _clip_t)
		sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone).slerp(target, k * float(entry[2])))

func _place_item_in_clip(sk: Skeleton3D) -> void:
	var hand_xf: Transform3D
	if _clip.get("left_item", false) and _clip_w > 0.5:
		var left := sk.find_bone(&"LeftHand")
		var mirror := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
		var right_rest := sk.get_bone_global_rest(_hand)
		var left_rest := sk.get_bone_global_rest(left)
		var grip_l := left_rest.affine_inverse() * mirror * right_rest * _grip * mirror
		hand_xf = sk.get_bone_global_pose(left) * grip_l
	else:
		_last_hand = sk.get_bone_global_pose(_hand)
		hand_xf = _last_hand * _turned_grip()
	var world := sk.global_transform * hand_xf
	var lift := float(_clip.get("lift", 0.0)) * smoothstep(0.0, 1.0, _clip_w)
	if lift != 0.0:
		var right := player.global_basis.x.normalized()
		world.basis = Basis(right, deg_to_rad(lift)) * world.basis
	var wb := world.basis.orthonormalized()
	item.global_transform = Transform3D(wb.scaled_local(Vector3.ONE * item_scale),
			world.origin + wb * item_offset)

func _resolve(sk: Skeleton3D) -> bool:
	if _upper < 0:
		_upper = sk.find_bone(&"RightUpperArm")
		_lower = sk.find_bone(&"RightLowerArm")
		_hand = sk.find_bone(&"RightHand")
	return _upper >= 0 and _lower >= 0 and _hand >= 0

func _swing_offsets() -> Vector4:
	if _anim == "":
		return Vector4.ZERO
	var keys: Array = MOVES[_anim]
	var last: Array = keys[keys.size() - 1]
	if _t >= float(last[0]):
		_anim = ""
		return Vector4.ZERO
	for i in range(1, keys.size()):
		var b: Array = keys[i]
		if _t <= float(b[0]):
			var a: Array = keys[i - 1]
			var k := smoothstep(float(a[0]), float(b[0]), _t)
			return Vector4(a[1], a[2], a[3], a[4]).lerp(Vector4(b[1], b[2], b[3], b[4]), k)
	return Vector4.ZERO

var _stop := 0.0

func hit_stop(seconds: float) -> void:
	_stop = maxf(_stop, seconds)

func _process_modification_with_delta(delta: float) -> void:
	if _stop > 0.0:
		_stop -= delta
		delta *= 0.06
	var sk := get_skeleton()
	if sk == null or player == null or not _resolve(sk):
		return
	_weight = move_toward(_weight, 1.0 if holding else 0.0, delta * 6.0)
	_t = hold_t if hold_t >= 0.0 else _t + delta
	var swing := _swing_offsets()
	_guard_w = move_toward(_guard_w, 1.0 if guard and holding else 0.0, delta * 10.0)
	swing += guard_pose * smoothstep(0.0, 1.0, _guard_w)
	_aim_w = move_toward(_aim_w, 1.0 if aim and holding else 0.0, delta * 8.0)
	swing += aim_pose * smoothstep(0.0, 1.0, _aim_w)
	_gun_w = move_toward(_gun_w, 1.0 if gun and holding else 0.0, delta * 8.0)
	if item != null:
		item.visible = holding and _weight > 0.5
	if _weight <= 0.0:
		_clip = {}
		_clip_name = ""
		return
	if player.is_crawling():
		_clip = {}
		_clip_name = ""
		if item != null and holding:
			var hand_xf := sk.get_bone_global_pose(_hand) * (_grip if _grip_ok else Transform3D.IDENTITY)
			var world := sk.global_transform * hand_xf
			var wb := world.basis.orthonormalized()
			item.global_transform = Transform3D(wb.scaled_local(Vector3.ONE * item_scale),
					world.origin + wb * item_offset)
		return

	var to_skel := sk.global_transform.affine_inverse() * player.global_transform
	var up := (to_skel.basis * Vector3.UP).normalized()
	var fwd := (to_skel.basis * Vector3.FORWARD).normalized()
	fwd = fwd.rotated(up, deg_to_rad(swing.z))
	var side := fwd.cross(up).normalized()
	var pitch: float = player._pitch
	var base := UPPER_LONG if long else UPPER
	var elbow := ELBOW
	var fp := (not long or gun) and player.is_local() and not player._third_person
	if fp:
		base = FP_UPPER
		elbow = FP_ELBOW
		swing.x *= 0.55
	var th_u := base + swing.x - pitch
	var th_l := th_u - elbow + swing.y
	var gw := smoothstep(0.0, 1.0, _gun_w)
	if gw > 0.0:
		var aw := gun_aim if fp else 0.0
		th_u = lerpf(th_u, lerpf(GUN_UPPER, gun_aim_upper, aw) + swing.x - pitch, gw)
		th_l = lerpf(th_l, lerpf(GUN_FORE, gun_aim_fore, aw) + swing.y - pitch, gw)
		swing.w = lerpf(swing.w, GUN_WRIST + swing.w, gw)
	var d_u := _dir(th_u, fwd, up)
	var d_l := _dir(th_l, fwd, up)

	var g_u := sk.get_bone_global_pose(_upper)
	var g_l := sk.get_bone_global_pose(_lower)
	var g_h := sk.get_bone_global_pose(_hand)
	if fp:
		var body_fwd := (to_skel.basis * Vector3.FORWARD).normalized()
		var sh := FP_SHOULDER.lerp(gun_aim_shoulder, gun_aim * smoothstep(0.0, 1.0, _gun_w))
		var shift := (body_fwd.cross(up).normalized() * sh.x + up * sh.y
				+ body_fwd * sh.z) * _weight
		g_u.origin += shift
		g_l.origin += shift
		g_h.origin += shift
	var len_u := g_u.origin.distance_to(g_l.origin)
	var len_l := g_l.origin.distance_to(g_h.origin)

	var q_u := Quaternion.IDENTITY.slerp(Quaternion((g_l.origin - g_u.origin).normalized(), d_u), _weight)
	var n_u := Transform3D(Basis(q_u) * g_u.basis, g_u.origin)
	var o_l := g_u.origin + (q_u * (g_l.origin - g_u.origin).normalized()) * len_u
	var cur_l := (q_u * (g_h.origin - g_l.origin)).normalized()
	var q_l := Quaternion.IDENTITY.slerp(Quaternion(cur_l, d_l), _weight)
	var n_l := Transform3D(Basis(q_l) * Basis(q_u) * g_l.basis, o_l)
	var o_h := o_l + (q_l * cur_l) * len_l
	var wrist := Basis(Quaternion(side, deg_to_rad(-swing.w * _weight)))
	var n_h := Transform3D(wrist * Basis(q_l) * Basis(q_u) * g_h.basis, o_h)

	var parent_u := sk.get_bone_global_pose(sk.get_bone_parent(_upper))
	var local_u := parent_u.affine_inverse() * n_u
	_set_local(sk, _upper, local_u)
	if fp:
		sk.set_bone_pose_position(_upper, local_u.origin)
	_set_local(sk, _lower, n_u.affine_inverse() * n_l)
	_set_local(sk, _hand, n_l.affine_inverse() * n_h)

	if item != null and holding:
		var fore := (q_l * cur_l).normalized()
		var hand_up := fore.rotated(side, deg_to_rad(90.0 - swing.w))
		var ahead := hand_up.rotated(side, -PI * 0.5)
		var b := Basis(ahead, hand_up, ahead.cross(hand_up)).orthonormalized()
		var palm := o_h + fore * (PALM / maxf(sk.global_basis.get_scale().x, 0.0001))
		_grip = n_h.affine_inverse() * Transform3D(b, palm)
		_grip_ok = true
		var world := sk.global_transform * Transform3D(b, palm)
		var wb := world.basis.orthonormalized()
		item.global_transform = Transform3D(wb.scaled_local(Vector3.ONE * item_scale),
				world.origin + wb * item_offset)

	_tick_clip(sk, delta)
	if not _clip.is_empty() and _grip_ok and item != null and holding:
		_place_item_in_clip(sk)

static func _dir(deg: float, fwd: Vector3, up: Vector3) -> Vector3:
	var a := deg_to_rad(deg)
	return (-cos(a) * fwd + sin(a) * up).normalized()

static func _set_local(sk: Skeleton3D, bone: int, local: Transform3D) -> void:
	sk.set_bone_pose_rotation(bone, Quaternion(local.basis.orthonormalized()))
