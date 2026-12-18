@tool
class_name HazoMonumentZone
extends Node3D

enum Kind {
	RADIATION,
	NO_BUILD,
}
enum Shape { BOX, CYLINDER }

const COLOURS := {
	Kind.RADIATION: Color(0.55, 0.95, 0.2, 0.22),
	Kind.NO_BUILD: Color(0.95, 0.25, 0.2, 0.22),
}

@export var kind := Kind.RADIATION:
	set(v):
		kind = v
		_refresh_preview()
@export var shape := Shape.BOX:
	set(v):
		shape = v
		_refresh_preview()
@export var size := Vector3(20, 10, 20):
	set(v):
		size = v
		_refresh_preview()
@export_range(0.0, 50.0, 0.5) var falloff := 4.0
@export_range(0.0, 100.0, 0.1) var strength := 1.0

var _volume: MeshInstance3D

func weight_at(world: Vector3) -> float:
	var p := global_transform.affine_inverse() * world
	var inside: float
	var column := kind == Kind.NO_BUILD
	if shape == Shape.BOX:
		var h := size * 0.5
		inside = minf(h.x - absf(p.x), h.z - absf(p.z))
		if not column:
			inside = minf(inside, h.y - absf(p.y - h.y))
	else:
		inside = size.x * 0.5 - Vector2(p.x, p.z).length()
		if not column:
			inside = minf(inside, size.y * 0.5 - absf(p.y - size.y * 0.5))
	if inside <= 0.0:
		return 0.0
	return 1.0 if falloff <= 0.0 else clampf(inside / falloff, 0.0, 1.0)

func _ready() -> void:
	_refresh_preview()

func _refresh_preview() -> void:
	if not HazoMonument.helpers_on() or not is_inside_tree():
		return
	if _volume == null:
		_volume = MeshInstance3D.new()
		_volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_volume, false, Node.INTERNAL_MODE_FRONT)
	if kind == Kind.NO_BUILD:
		var c: Color = COLOURS[kind]
		_volume.material_override = HazoMonumentFloor.sheet_material(Color(c, 0.4), true)
		if shape == Shape.BOX:
			var plane := PlaneMesh.new()
			plane.size = Vector2(size.x, size.z)
			_volume.mesh = plane
		else:
			var disc := CylinderMesh.new()
			disc.top_radius = size.x * 0.5
			disc.bottom_radius = size.x * 0.5
			disc.height = 0.001
			disc.radial_segments = 48
			_volume.mesh = disc
		_volume.position = Vector3(0, HazoMonumentFloor.SHEET_LIFT, 0)
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOURS[kind]
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_volume.material_override = mat
	if shape == Shape.BOX:
		var box := BoxMesh.new()
		box.size = size
		_volume.mesh = box
	else:
		var cyl := CylinderMesh.new()
		cyl.top_radius = size.x * 0.5
		cyl.bottom_radius = size.x * 0.5
		cyl.height = size.y
		_volume.mesh = cyl
	_volume.position = Vector3(0, size.y * 0.5, 0)
