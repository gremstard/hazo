class_name HazoLoading
extends CanvasLayer

const GIVE_UP_AFTER := 25.0
const SETTLED_FRAMES := 20
const SETTLED_TASKS := 2
const GROUND_WAIT_MAX := 12.0

var _bar: ColorRect
var _track: ColorRect
var _root: Control
var _t := 0.0
var _done := false

static func enter(tree: SceneTree, scene_path: String, world_name: String,
		subtitle: String) -> void:
	var l := HazoLoading.new()
	l.layer = 100
	l.name = "Loading"
	tree.root.add_child(l)
	l._build(world_name, subtitle)
	l._load(scene_path)

func _build(world_name: String, subtitle: String) -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(UiKit.BG, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var centre := VBoxContainer.new()
	centre.set_anchors_preset(Control.PRESET_CENTER)
	centre.grow_horizontal = Control.GROW_DIRECTION_BOTH
	centre.grow_vertical = Control.GROW_DIRECTION_BOTH
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", 6)
	_root.add_child(centre)
	var title := UiKit.title(world_name, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	centre.add_child(title)
	var sub := UiKit.caption(subtitle)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	centre.add_child(sub)

	_track = ColorRect.new()
	_track.color = Color(UiKit.TEXT, 0.08)
	_track.anchor_left = 0.3
	_track.anchor_right = 0.7
	_track.anchor_top = 0.82
	_track.anchor_bottom = 0.82
	_track.offset_bottom = 3
	_root.add_child(_track)
	_bar = ColorRect.new()
	_bar.color = Color(UiKit.TEXT, 0.55)
	_bar.size = Vector2(0, 3)
	_track.add_child(_bar)

func _process(delta: float) -> void:
	_t += delta
	if _track != null and _bar != null:
		var w := _track.size.x
		var seg := w * 0.22
		var x := fposmod(_t * 0.6, 1.0) * (w + seg) - seg
		_bar.position = Vector2(maxf(x, 0.0), 0)
		_bar.size = Vector2(clampf(minf(seg, x + seg), 0.0, w - maxf(x, 0.0)), 3)
	if not _done and _t > GIVE_UP_AFTER:
		_finish()

func _load(scene_path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	ResourceLoader.load_threaded_request(scene_path)
	while ResourceLoader.load_threaded_get_status(scene_path) \
			== ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene
	if packed == null:
		_finish()
		return
	get_tree().change_scene_to_packed(packed)
	_wait_for_ground()

func _wait_for_ground() -> void:
	var world: Node = null
	while world == null and not _done:
		await get_tree().process_frame
		world = get_tree().current_scene
		if world != null and not (world is HazoWorld):
			world = null
	if _done:
		return
	var hw := world as HazoWorld
	if multiplayer.is_server():
		while not hw._spawned and not _done:
			await get_tree().process_frame
	else:
		while hw.player == null and not _done:
			await get_tree().process_frame
	await _preload(hw)
	_finish()

func _preload(hw: HazoWorld) -> void:
	var map: Node = null
	for n in hw.find_children("*", "CanvasLayer", true, false):
		if n.has_method(&"prebake"):
			map = n
			break
	if map != null:
		map.call(&"prebake")
	var engine: Object = Engine.get_singleton(&"VoxelEngine") \
			if Engine.has_singleton(&"VoxelEngine") else null
	var started := _t
	var quiet := 0
	while not _done and _t - started < GROUND_WAIT_MAX:
		await get_tree().process_frame
		var busy := 0
		if engine != null:
			var tasks: Dictionary = engine.call(&"get_stats").get("tasks", {})
			for k in [&"streaming", &"generation", &"meshing", &"main_thread"]:
				busy += int(tasks.get(String(k), 0))
		quiet = quiet + 1 if busy <= SETTLED_TASKS else 0
		var map_ready := map == null or bool(map.call(&"is_baked"))
		if quiet >= SETTLED_FRAMES and map_ready:
			break
	print("HazoLoading: ground settled %.1fs after the spawn" % (_t - started))

func _finish() -> void:
	if _done:
		return
	_done = true
	print("HazoLoading: in the world after %.1fs" % _t)
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.45)
	tw.tween_callback(queue_free)
