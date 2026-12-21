class_name HazoItemIcons
extends Node

const SIZE := 128

static var _cache := {}
var _queue: Array[StringName] = []
var _busy := false

signal ready_icon(id: StringName)

func prewarm() -> void:
	for id in HazoItems.DEFS:
		icon(StringName(id))

func icon(id: StringName) -> Texture2D:
	if str(id).contains(":"):
		id = HazoCrafting.base_of(id)
	elif id == &"oil":
		id = &"crude_oil"
	if _cache.has(id):
		return _cache[id]
	if not _queue.has(id):
		_queue.append(id)
		if not _busy:
			_render_next.call_deferred()
	return null

func _render_next() -> void:
	if _queue.is_empty() or DisplayServer.get_name() == "headless":
		_busy = false
		return
	_busy = true
	var id: StringName = _queue.pop_front()
	var look := HazoItems.look(id)
	if look.is_empty():
		_cache[id] = null
		_render_next()
		return
	var img: Image = await render_image(id, SIZE)
	_cache[id] = ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null
	ready_icon.emit(id)
	_render_next()

func render_image(id: StringName, px: int) -> Image:
	var look := HazoItems.look(id)
	if look.is_empty():
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	vp.add_child(sun)
	var mi := MeshInstance3D.new()
	mi.mesh = look["mesh"]
	vp.add_child(mi)
	var ab: AABB = look["aabb"]
	var long := maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
	var fat := Vector3.ONE
	var sizes := [ab.size.x, ab.size.y, ab.size.z]
	sizes.sort()
	if sizes[1] < long * 0.25:
		for i in 3:
			if ab.size[i] < long * 0.999 and ab.size[i] > 0.0:
				fat[i] = clampf(long / 8.0 / ab.size[i], 1.0, 4.0)
	if fat != Vector3.ONE:
		var axis := 0 if ab.size.x == long else (1 if ab.size.y == long else 2)
		var tilt := Basis(Vector3.FORWARD, deg_to_rad(-45.0)) if axis == 1 \
				else Basis(Vector3.UP, deg_to_rad(90.0 if axis == 2 else 0.0)) \
						* Basis(Vector3.FORWARD, deg_to_rad(45.0))
		mi.transform = Transform3D(tilt * Basis.from_scale(fat), Vector3.ZERO)
		ab = mi.transform * ab
	var c := ab.get_center()
	var r := maxf(ab.size.length() * 0.5, 0.001)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = r * 1.55
	cam.near = r * 0.05
	cam.far = r * 20.0
	vp.add_child(cam)
	cam.position = c + Vector3(1.0, 0.9, 1.3).normalized() * r * 4.0
	cam.look_at(c)
	cam.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
