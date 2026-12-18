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

const _SHEET_CODE := """
shader_type spatial;
render_mode %s cull_disabled, shadows_disabled;
uniform vec4 colour : source_color = vec4(1.0);
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z *= 1.002;   // reverse depth: bigger is nearer
}
void fragment() {
	ALBEDO = colour.rgb;
	%s
}
"""
static var _shaders := {}
const SHEET_LIFT := 0.05

static func sheet_material(colour: Color, see_through: bool) -> ShaderMaterial:
	if not _shaders.has(see_through):
		var sh := Shader.new()
		sh.code = _SHEET_CODE % (["unshaded,", "ALPHA = colour.a;"] if see_through
				else ["", "ROUGHNESS = 1.0;"])
		_shaders[see_through] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[see_through]
	m.set_shader_parameter(&"colour", colour)
	return m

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
	_sheet.material_override = sheet_material(COLOURS[kind], false)
	var plane := PlaneMesh.new()
	plane.size = size
	_sheet.mesh = plane
	_sheet.position = Vector3(0, SHEET_LIFT, 0)
