class_name HazoCharacterView
extends SubViewportContainer

const MODEL := "res://assets/cnt.glb"

var _view: SubViewport
var _pivot: Node3D
var _drag := false

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.7
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	_view.add_child(sun)
	_pivot = Node3D.new()
	_pivot.rotation_degrees.y = -20.0
	_view.add_child(_pivot)
	var scene := load(MODEL) as PackedScene
	if scene != null:
		var body := scene.instantiate() as Node3D
		_pivot.add_child(body)
		var sk := body.find_child("*Skeleton*", true, false) as Skeleton3D
		if sk != null:
			HazoPlayer.fix_motion_scale(sk)
		var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim != null:
			if not anim.has_animation_library(&"ual1"):
				var lib := load(HazoPlayer.UAL1) as AnimationLibrary
				if lib != null:
					anim.add_animation_library(&"ual1", lib)
			if anim.has_animation(&"ual1/Idle"):
				anim.play(&"ual1/Idle")
	var cam := Camera3D.new()
	cam.fov = 28.0
	cam.current = true
	_view.add_child(cam)
	cam.position = Vector3(0, 0.95, 5.6)
	cam.look_at(Vector3(0, 0.86, 0))

func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		_drag = mb.pressed
		accept_event()
	var mm := event as InputEventMouseMotion
	if mm != null and _drag:
		_pivot.rotate_y(mm.relative.x * 0.012)
		accept_event()
