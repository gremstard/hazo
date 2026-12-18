class_name MapScreen
extends CanvasLayer

@export var world: Node3D

const MAP_RESOLUTION := 512
const BIOME_COLORS := [
	Color(0.30, 0.52, 0.20),
	Color(0.84, 0.78, 0.55),
	Color(0.80, 0.68, 0.38),
	Color(0.46, 0.44, 0.44),
]

var _open := false
var _baked := false
var _texture: ImageTexture
var _map_rect: TextureRect
var _overlay: Control
var _marker: Control
var _status: Label
var _coords: Label

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	centre.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UiKit.title("Map", 28))

	var frame := Control.new()
	frame.custom_minimum_size = Vector2(760, 520)
	box.add_child(frame)

	_map_rect = TextureRect.new()
	_map_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_map_rect)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_overlay.resized.connect(_overlay.queue_redraw)
	frame.add_child(_overlay)

	_marker = Control.new()
	_marker.custom_minimum_size = Vector2(14, 14)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.draw.connect(_draw_marker)
	frame.add_child(_marker)

	_status = UiKit.caption("")
	box.add_child(_status)
	_coords = UiKit.caption("")
	box.add_child(_coords)
	box.add_child(UiKit.caption("[M] close"))

	visible = false

func _input(event: InputEvent) -> void:
	if _open and HazoDev.is_dev() and event is InputEventMouseButton \
			and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_teleport_to(event.position)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"open_map") and not UiKit.typing(self):
		_toggle()
		get_viewport().set_input_as_handled()
	elif _open and event.is_action_pressed(&"ui_cancel"):
		_toggle()
		get_viewport().set_input_as_handled()

func _toggle() -> void:
	_open = not _open
	visible = _open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _open \
			else Input.MOUSE_MODE_CAPTURED
	if _open and not _baked:
		_bake.call_deferred()

func prebake() -> void:
	if not _baked:
		_bake()

func is_baked() -> bool:
	return _baked

var _baking := false

func _bake() -> void:
	if _baking or _baked:
		return
	var biomes: Resource = _biomes()
	if biomes == null:
		_status.text = "No world loaded."
		return
	_baking = true
	_status.text = "Drawing map..."
	var ext: Vector2 = _playable(biomes)
	var h_res := MAP_RESOLUTION
	var v_res := int(round(float(MAP_RESOLUTION) * (ext.y / ext.x)))
	var img := Image.create_empty(h_res, v_res, false, Image.FORMAT_RGB8)
	var task := WorkerThreadPool.add_task(_paint.bind(img, biomes, ext), false, "map bake")
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_baking = false
	if not is_inside_tree():
		return
	_texture = ImageTexture.create_from_image(img)
	_map_rect.texture = _texture
	_baked = true
	_overlay.queue_redraw()
	_status.text = "%.0f x %.0f m   seed %d" % [biomes.map_size.x, biomes.map_size.y, biomes.seed]

func _paint(img: Image, biomes: Resource, ext: Vector2) -> void:
	var h_res := img.get_width()
	var v_res := img.get_height()
	for py in v_res:
		var z: float = -ext.y + (float(py) + 0.5) * (ext.y * 2.0 / v_res)
		for px in h_res:
			var x: float = -ext.x + (float(px) + 0.5) * (ext.x * 2.0 / h_res)
			img.set_pixel(px, py, _colour_at(biomes, x, z))

func _colour_at(biomes: Resource, x: float, z: float) -> Color:
	var h: float = biomes.height(x, z)
	if h < biomes.sea_level:
		var depth: float = clampf((biomes.sea_level - h) / 30.0, 0.0, 1.0)
		return Color(0.16, 0.38, 0.58).lerp(Color(0.05, 0.13, 0.30), depth)
	var w: PackedFloat32Array = biomes.weights(x, z)
	var c := Color(0, 0, 0)
	for i in 4:
		c += BIOME_COLORS[i] * w[i]
	return c * clampf(0.70 + h / 150.0, 0.45, 1.35)

func _process(_delta: float) -> void:
	if not _open or not _baked:
		return
	_marker.queue_redraw()
	var p := _player()
	if p != null:
		var pos: Vector3 = p.global_position
		_coords.text = "You: %.0f, %.0f" % [pos.x, pos.z]

func _draw_marker() -> void:
	var p := _player()
	var biomes: Resource = _biomes()
	if p == null or biomes == null or _texture == null:
		return
	var frame_size: Vector2 = _marker.get_parent_control().size
	var tex_size: Vector2 = _texture.get_size()
	var scale: float = minf(frame_size.x / tex_size.x, frame_size.y / tex_size.y)
	var drawn: Vector2 = tex_size * scale
	var origin: Vector2 = (frame_size - drawn) * 0.5

	var ext: Vector2 = _playable(biomes)
	var to_map := func(pos: Vector3) -> Vector2:
		var u: float = clampf(pos.x / (ext.x * 2.0) + 0.5, 0.0, 1.0)
		var v: float = clampf(pos.z / (ext.y * 2.0) + 0.5, 0.0, 1.0)
		return origin + Vector2(u, v) * drawn

	var hp := p as HazoPlayer
	if hp != null and not hp.net_death_cause.is_empty():
		_draw_skull(to_map.call(hp.net_death_spot))

	var at: Vector2 = to_map.call(p.global_position)
	_marker.draw_circle(at, 6.0, Color(0, 0, 0, 0.8))
	_marker.draw_circle(at, 4.0, Color(1.0, 0.95, 0.4))
	var fwd := -p.global_basis.z
	var facing := Vector2(fwd.x, fwd.z).normalized() * 12.0
	_marker.draw_line(at, at + facing, Color(1.0, 0.95, 0.4), 2.0)

func _map_area() -> Rect2:
	var frame_size: Vector2 = _marker.get_parent_control().size
	var tex_size: Vector2 = _texture.get_size()
	var scale: float = minf(frame_size.x / tex_size.x, frame_size.y / tex_size.y)
	var drawn: Vector2 = tex_size * scale
	return Rect2((frame_size - drawn) * 0.5, drawn)

const ROAD_PAVED := Color(0.20, 0.20, 0.22)
const ROAD_PAVED_EDGE := Color(0.85, 0.82, 0.72, 0.9)
const ROAD_DIRT := Color(0.62, 0.45, 0.27)
const SITE_FONT := {HazoRoads.Tier.LARGE: 20, HazoRoads.Tier.MEDIUM: 15, HazoRoads.Tier.SMALL: 11}

func _draw_overlay() -> void:
	var biomes: Resource = _biomes()
	if biomes == null or _texture == null or biomes.get("roads") == null:
		return
	var roads: HazoRoads = biomes.roads
	var area := _map_area()
	var ext: Vector2 = _playable(biomes)
	var px := func(pos: Vector3) -> Vector2:
		return area.position + Vector2(pos.x / (ext.x * 2.0) + 0.5, pos.z / (ext.y * 2.0) + 0.5) * area.size
	for paint in [HazoRoads.Paint.DIRT, HazoRoads.Paint.PAVED]:
		for r: Dictionary in roads.routes:
			if int(r["paint"]) != paint:
				continue
			var pts := PackedVector2Array()
			for p: Vector3 in r["points"]:
				pts.append(px.call(p))
			if pts.size() < 2:
				continue
			if paint == HazoRoads.Paint.PAVED:
				_overlay.draw_polyline(pts, ROAD_PAVED_EDGE, 3.6, true)
				_overlay.draw_polyline(pts, ROAD_PAVED, 2.2, true)
			else:
				_overlay.draw_polyline(pts, ROAD_DIRT, 2.0, true)
	var font := UiKit.font()
	var order: Array = roads.sites.filter(func(s): return SITE_FONT.has(int(s["tier"])))
	order.sort_custom(func(a, b): return int(a["tier"]) > int(b["tier"]))
	var taken: Array[Rect2] = []
	for s: Dictionary in order:
		var size: int = SITE_FONT[int(s["tier"])]
		var text := String(HazoLoot.kind_of(s)).capitalize()
		var at: Vector2 = px.call(s["pos"])
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
		var placed := Rect2()
		for above: bool in [true, false]:
			var top := at.y - tw.y - 3.0 if above else at.y + 4.0
			var r := Rect2(Vector2(at.x - tw.x * 0.5, top), tw)
			r.position.x = clampf(r.position.x, area.position.x + 2.0, area.end.x - tw.x - 2.0)
			r.position.y = clampf(r.position.y, area.position.y + 2.0, area.end.y - tw.y - 2.0)
			if not taken.any(func(t: Rect2): return t.grow(2.0).intersects(r)):
				placed = r
				break
		_overlay.draw_circle(at, 2.5 + size * 0.12, Color(0, 0, 0, 0.75))
		if placed.size == Vector2.ZERO:
			continue
		taken.append(placed)
		var base := placed.position + Vector2(0, font.get_ascent(size))
		_overlay.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
				maxi(3, size / 4), Color(0, 0, 0, 0.85))
		_overlay.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
				Color(1.0, 0.93, 0.62))

func _draw_skull(at: Vector2) -> void:
	var red := Color(0.78, 0.12, 0.10)
	var bone := Color(0.96, 0.94, 0.90)
	_marker.draw_circle(at, 10.0, Color(0, 0, 0, 0.8))
	_marker.draw_circle(at, 8.5, red)
	_marker.draw_circle(at + Vector2(0, -1.2), 5.0, bone)
	_marker.draw_rect(Rect2(at + Vector2(-3.0, 1.5), Vector2(6.0, 3.6)), bone)
	_marker.draw_circle(at + Vector2(-2.0, -1.0), 1.4, red)
	_marker.draw_circle(at + Vector2(2.0, -1.0), 1.4, red)
	_marker.draw_rect(Rect2(at + Vector2(-0.5, 1.2), Vector2(1.0, 1.2)), red)
	_marker.draw_line(at + Vector2(-1.0, 3.6), at + Vector2(-1.0, 5.1), red, 0.8)
	_marker.draw_line(at + Vector2(1.0, 3.6), at + Vector2(1.0, 5.1), red, 0.8)

func _teleport_to(screen_pos: Vector2) -> void:
	var biomes: Resource = _biomes()
	var p := _player()
	if biomes == null or p == null or _texture == null:
		return
	var frame: Control = _marker.get_parent_control()
	var frame_size: Vector2 = frame.size
	var tex_size: Vector2 = _texture.get_size()
	var scale: float = minf(frame_size.x / tex_size.x, frame_size.y / tex_size.y)
	var drawn: Vector2 = tex_size * scale
	var origin: Vector2 = (frame_size - drawn) * 0.5

	var local: Vector2 = screen_pos - frame.global_position - origin
	if local.x < 0.0 or local.y < 0.0 or local.x > drawn.x or local.y > drawn.y:
		return
	var ext: Vector2 = _playable(biomes)
	var wx: float = (local.x / drawn.x - 0.5) * ext.x * 2.0
	var wz: float = (local.y / drawn.y - 0.5) * ext.y * 2.0
	wx = clampf(wx, -ext.x + 4.0, ext.x - 4.0)
	wz = clampf(wz, -ext.y + 4.0, ext.y - 4.0)
	var wy: float = maxf(biomes.height(wx, wz) + 3.0, biomes.sea_level + 0.5)
	Net.dev_teleport(Vector3(wx, wy, wz))
	_toggle()

func _playable(biomes: Resource) -> Vector2:
	return biomes.map_size * 0.5

func _biomes() -> Resource:
	return world.get("biomes") as Resource if world != null else null

func _player() -> Node3D:
	return world.get("player") as Node3D if world != null else null
