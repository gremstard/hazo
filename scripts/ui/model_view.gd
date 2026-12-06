class_name HazoModelView
extends SubViewportContainer

var _view: SubViewport
var _pivot: Node3D
var _model: MeshInstance3D
var _cam: Camera3D
var _id := &""

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.6
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	_view.add_child(sun)
	_pivot = Node3D.new()
	_view.add_child(_pivot)
	_model = MeshInstance3D.new()
	_pivot.add_child(_model)
	_cam = Camera3D.new()
	_cam.current = true
	_view.add_child(_cam)

func show_item(id: StringName) -> void:
	if id == _id:
		return
	_id = id
	var look := HazoItems.look(id) if id != &"" else {}
	_model.mesh = look.get("mesh", null)
	if look.is_empty():
		return
	var ab: AABB = look["aabb"]
	var r := maxf(ab.size.length() * 0.5, 0.001)
	_model.position = -ab.get_center()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = r * 2.3
	_cam.near = r * 0.05
	_cam.far = r * 20.0
	_cam.position = Vector3(0, r * 1.4, r * 4.0)
	_cam.look_at(Vector3.ZERO)

func _process(delta: float) -> void:
	if is_visible_in_tree() and _model.mesh != null:
		_pivot.rotate_y(delta * 0.8)
