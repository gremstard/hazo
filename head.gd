class_name LookModifier
extends SkeletonModifier3D

@export var player: CharacterBody3D

var pitch = 0
var skeleton = 0
var head = 0
var current = 0
var tilt = 0

func _process_modification() -> void:
	pitch = -player.pitch
	skeleton = get_skeleton()
	head = skeleton.find_bone("Head")
	current = skeleton.get_bone_pose_rotation(head)
	tilt = Quaternion(Vector3.RIGHT, deg_to_rad(pitch))
	skeleton.set_bone_pose_rotation(head, current * tilt)
