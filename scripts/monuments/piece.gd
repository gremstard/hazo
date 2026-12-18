@tool
class_name HazoMonumentPiece
extends Node3D

const PAINT_SHADER := "res://shaders/toon_paint.gdshader"

@export var paint_color := Color(1, 1, 1, 0):
	set(v):
		paint_color = v
		_apply_paint()
@export var paint_texture: Texture2D:
	set(v):
		paint_texture = v
		_apply_paint()
@export_range(0.25, 16.0, 0.25) var paint_scale := 2.0:
	set(v):
		paint_scale = v
		_apply_paint()

static var _materials := {}

func _ready() -> void:
	_apply_paint()

func is_painted() -> bool:
	return paint_color.a > 0.0

func _apply_paint() -> void:
	if not is_inside_tree():
		return
	var mat: Material = paint_material(paint_color, paint_texture, paint_scale) if is_painted() else null
	for n in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = mat
		HazoPackImport.add_outlines((n as MeshInstance3D).mesh, true)

static func paint_material(color: Color, texture: Texture2D, scale: float) -> ShaderMaterial:
	var key := "%s|%s|%s" % [color.to_html(false), texture.resource_path if texture else "", scale]
	var m: ShaderMaterial = _materials.get(key)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = load(PAINT_SHADER)
		m.set_shader_parameter("albedo_color", Color(color, 1.0))
		if texture != null:
			m.set_shader_parameter("albedo_texture", texture)
		m.set_shader_parameter("paint_scale", scale)
		m.next_pass = HazoPackImport.outline_material()
		_materials[key] = m
	return m
