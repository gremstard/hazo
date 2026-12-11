class_name HazoSwingTrail
extends MeshInstance3D

const LENGTH := 0.09
const RECORD := 0.34
const COLOR := Color(1.0, 1.0, 1.0, 0.3)
const BAND := 0.72
const NEAR := 0.35
const FADE := 0.45

var follow: MeshInstance3D

var _im := ImmediateMesh.new()
var _samples: Array = []
var _until := -1.0
var _tip_local := Vector3.ZERO
var _base_local := Vector3.ZERO

func _ready() -> void:
	top_level = true
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
	material_override = mat
	visible = false

func start(grip := 0.0) -> void:
	if follow == null or follow.mesh == null:
		return
	var box := follow.mesh.get_aabb()
	var centre := box.get_center()
	var hand := centre - Vector3.UP * grip
	_tip_local = Vector3(centre.x, box.end.y, centre.z)
	_base_local = hand.lerp(_tip_local, BAND)
	_samples.clear()
	_until = _now() + RECORD
	visible = true

func _process(_delta: float) -> void:
	if not visible:
		return
	var now := _now()
	if now < _until and follow != null and follow.visible:
		var xf := follow.global_transform
		_samples.append([now, xf * _tip_local, xf * _base_local])
	while not _samples.is_empty() and now - float(_samples[0][0]) > LENGTH:
		_samples.pop_front()
	_im.clear_surfaces()
	if _samples.size() < 2:
		if now >= _until:
			visible = false
		return
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.INF
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for s in _samples:
		var k := clampf(1.0 - (now - float(s[0])) / LENGTH, 0.0, 1.0)
		var c := COLOR
		c.a *= k * k * clampf(((s[1] as Vector3).distance_to(eye) - NEAR) / FADE, 0.0, 1.0)
		_im.surface_set_color(c)
		_im.surface_add_vertex(s[1])
		var cb := c
		cb.a = 0.0
		_im.surface_set_color(cb)
		_im.surface_add_vertex(s[2])
	_im.surface_end()

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
