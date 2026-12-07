@tool
class_name HazoMonumentFloor
extends Node3D

enum Kind { ASPHALT, CONCRETE, DIRT, GRAVEL }

const COLOURS := {
	Kind.ASPHALT: Color(0.47, 0.46, 0.45),
	Kind.CONCRETE: Color(0.68, 0.67, 0.63),
	Kind.DIRT: Color(0.55, 0.42, 0.3),
	Kind.GRAVEL: Color(0.6, 0.57, 0.52),
}

@export var kind := Kind.CONCRETE:
	set(v):
		kind = v
		_refresh_preview()
@export var size := Vector2(10, 10):
	set(v):
		size = v
		_refresh_preview()

var _sheet: MeshInstance3D

func covers(world: Vector3) -> bool:
	var p := global_transform.affine_inverse() * world
	return absf(p.x) <= size.x * 0.5 and absf(p.z) <= size.y * 0.5

func _ready() -> void:
	_refresh_preview()

func _refresh_preview() -> void:
	if not HazoMonument.helpers_on() or not is_inside_tree():
		return
	if _sheet == null:
		_sheet = MeshInstance3D.new()
		_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sheet, false, Node.INTERNAL_MODE_FRONT)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOURS[kind]
	mat.roughness = 1.0
	_sheet.material_override = mat
	var plane := PlaneMesh.new()
	plane.size = size
	_sheet.mesh = plane
	_sheet.position = Vector3(0, 0.02, 0)
