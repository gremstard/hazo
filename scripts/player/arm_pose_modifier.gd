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

func _ready() -> void:
	active = true

func play(kind: String) -> void:
	if MOVES.has(kind):
		_anim = kind
		_t = 0.0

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

func _process_modification_with_delta(delta: float) -> void:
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
	if item != null:
		item.visible = holding and _weight > 0.5
	if _weight <= 0.0:
		return

	var to_skel := sk.global_transform.affine_inverse() * player.global_transform
	var up := (to_skel.basis * Vector3.UP).normalized()
	var fwd := (to_skel.basis * Vector3.FORWARD).normalized()
	fwd = fwd.rotated(up, deg_to_rad(swing.z))
	var side := fwd.cross(up).normalized()
	var pitch: float = player._pitch
	var base := UPPER_LONG if long else UPPER
	var elbow := ELBOW
	var fp := not long and player.is_local() and not player._third_person
	if fp:
		base = FP_UPPER
		elbow = FP_ELBOW
		swing.x *= 0.55
	var th_u := base + swing.x - pitch
	var th_l := th_u - elbow + swing.y
	var d_u := _dir(th_u, fwd, up)
	var d_l := _dir(th_l, fwd, up)

	var g_u := sk.get_bone_global_pose(_upper)
	var g_l := sk.get_bone_global_pose(_lower)
	var g_h := sk.get_bone_global_pose(_hand)
	if fp:
		var body_fwd := (to_skel.basis * Vector3.FORWARD).normalized()
		var shift := (body_fwd.cross(up).normalized() * FP_SHOULDER.x + up * FP_SHOULDER.y
				+ body_fwd * FP_SHOULDER.z) * _weight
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
		var world := sk.global_transform * Transform3D(b, palm)
		var wb := world.basis.orthonormalized()
		item.global_transform = Transform3D(wb.scaled_local(Vector3.ONE * item_scale),
				world.origin + wb * item_offset)

static func _dir(deg: float, fwd: Vector3, up: Vector3) -> Vector3:
	var a := deg_to_rad(deg)
	return (-cos(a) * fwd + sin(a) * up).normalized()

static func _set_local(sk: Skeleton3D, bone: int, local: Transform3D) -> void:
	sk.set_bone_pose_rotation(bone, Quaternion(local.basis.orthonormalized()))
