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
	set_notify_transform(true)
	_refresh_preview()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE, NOTIFICATION_EXIT_TREE, NOTIFICATION_TRANSFORM_CHANGED, \
				NOTIFICATION_VISIBILITY_CHANGED:
			_repaint_soon()

static func _terrain() -> ShaderMaterial:
	if Engine.is_editor_hint():
		return null
	var world: Object = load("res://scripts/world/world.gd").get("current")
	return world.get("terrain_material") as ShaderMaterial if world != null else null

static var _repaint_queued := false

static func _repaint_soon() -> void:
	if _repaint_queued or _terrain() == null:
		return
	_repaint_queued = true
	(Engine.get_main_loop() as SceneTree).process_frame.connect(paint_terrain, CONNECT_ONE_SHOT)

const MAX_PAINTED := 64

static var _floor_tex: ImageTexture

static func floor_texture() -> ImageTexture:
	var img := Image.create_empty(MAX_PAINTED, 3, false, Image.FORMAT_RGBAF)
	if _floor_tex == null:
		_floor_tex = ImageTexture.create_from_image(img)
	else:
		_floor_tex.update(img)
	return _floor_tex

static func paint_terrain() -> void:
	_repaint_queued = false
	if _terrain() == null or _floor_tex == null:
		return
	var img := Image.create_empty(MAX_PAINTED, 3, false, Image.FORMAT_RGBAF)
	var count := 0
	var tree := Engine.get_main_loop() as SceneTree
	var floors: Array = tree.root.find_children("*", "HazoMonumentFloor", true, false)
	for n in floors:
		var f := n as HazoMonumentFloor
		if not f.is_visible_in_tree() or f.is_queued_for_deletion() or count >= MAX_PAINTED:
			continue
		var t := f.global_transform
		var ax := Vector2(t.basis.x.x, t.basis.x.z)
		var sx := ax.length()
		var sz := Vector2(t.basis.z.x, t.basis.z.z).length()
		ax = ax / sx if sx > 0.0001 else Vector2.RIGHT
		img.set_pixel(count, 0, Color(t.origin.x, t.origin.z, f.size.x * 0.5 * sx, f.size.y * 0.5 * sz))
		img.set_pixel(count, 1, Color(ax.x, ax.y, float(f.kind), t.origin.y))
		count += 1
	for k in Kind.size():
		img.set_pixel(k, 2, COLOURS[k].srgb_to_linear())
	img.set_pixel(4, 2, Color(count, 0, 0, 0))
	_floor_tex.update(img)

func _refresh_preview() -> void:
	_repaint_soon()
	if not HazoMonument.helpers_on() or not is_inside_tree():
		return
	if not Engine.is_editor_hint():
		if _sheet != null:
			_sheet.queue_free()
			_sheet = null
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
