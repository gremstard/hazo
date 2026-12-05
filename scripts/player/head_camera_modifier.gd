class_name HeadCameraModifier
extends SkeletonModifier3D

@export var camera: Camera3D
@export var head_attachment: BoneAttachment3D
@export var head_bone_name: StringName = &"Head"

@export_range(0.0, 1.0) var movement_tfps: float = 1.0
@export_range(0.0, 1.0) var rotation_tfps: float = 1.0
@export var eye_offset: Vector3 = Vector3(0.0, 0.06, 0.12)

@export var hide_head: bool = true
@export var hidden_bone_name: StringName = &"Head"
@export var hidden_head_scale: float = 0.01
@export var shadow_bone_name: StringName = &""

var stable_eye_height: float = 1.62
var yaw: float = 0.0
var pitch: float = 0.0
var body: Node3D

var _head_idx: int = -1
var _hidden_idx: int = -1
var _shadow_idx: int = -1

func _ready() -> void:
	active = true

func _resolve_bone(skeleton: Skeleton3D) -> void:
	if _head_idx >= 0:
		return
	_hidden_idx = skeleton.find_bone(hidden_bone_name)
	if shadow_bone_name != &"":
		_shadow_idx = skeleton.find_bone(shadow_bone_name)
	_head_idx = skeleton.find_bone(head_bone_name)
	if _head_idx < 0:
		push_error("HeadCameraModifier: bone '%s' not found on %s. Available head-ish bones: %s"
				% [head_bone_name, skeleton.name, _head_candidates(skeleton)])

func _head_candidates(skeleton: Skeleton3D) -> Array:
	var out: Array = []
	for i in skeleton.get_bone_count():
		var n: String = skeleton.get_bone_name(i)
		if n.to_lower().contains("head") or n.to_lower().contains("neck"):
			out.append(n)
	return out

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or camera == null or body == null:
		return
	_resolve_bone(skeleton)
	if _head_idx < 0:
		return

	var to_body: Transform3D = _skeleton_to_body(skeleton)
	var bone_in_body: Transform3D = to_body * skeleton.get_bone_global_pose(_head_idx)
	var rest_in_body: Transform3D = to_body * skeleton.get_bone_global_rest(_head_idx)

	var dev: Quaternion = Quaternion(rest_in_body.basis.orthonormalized()).inverse() \
			* Quaternion(bone_in_body.basis.orthonormalized())
	var scaled_dev: Quaternion = Quaternion.IDENTITY.slerp(dev.normalized(), rotation_tfps)

	var look_blend := Basis(Vector3.RIGHT, deg_to_rad(pitch * rotation_tfps))

	var offset: Vector3 = (Basis(scaled_dev) * look_blend) * eye_offset
	var stable_pos := Vector3(offset.x, stable_eye_height, offset.z)
	var animated_pos: Vector3 = bone_in_body.origin + offset
	var local_pos: Vector3 = stable_pos.lerp(animated_pos, movement_tfps)

	var aim := Basis(Vector3.RIGHT, deg_to_rad(pitch))
	var local_basis := Basis(scaled_dev) * aim

	camera.global_transform = body.global_transform * Transform3D(local_basis, local_pos)

	if _head_idx >= 0 and rotation_tfps > 0.0:
		var current: Quaternion = skeleton.get_bone_pose_rotation(_head_idx)
		skeleton.set_bone_pose_rotation(_head_idx,
				current * Quaternion(Vector3.RIGHT, deg_to_rad(-pitch * rotation_tfps)))

	if _shadow_idx >= 0:
		skeleton.set_bone_pose_position(_shadow_idx, skeleton.get_bone_pose_position(_head_idx))
		skeleton.set_bone_pose_rotation(_shadow_idx, skeleton.get_bone_pose_rotation(_head_idx))
		skeleton.set_bone_pose_scale(_shadow_idx, skeleton.get_bone_pose_scale(_head_idx))
	if hide_head and _hidden_idx >= 0:
		skeleton.set_bone_pose_scale(_hidden_idx, Vector3.ONE * hidden_head_scale)

func _skeleton_to_body(skeleton: Skeleton3D) -> Transform3D:
	return body.global_transform.affine_inverse() * skeleton.global_transform
