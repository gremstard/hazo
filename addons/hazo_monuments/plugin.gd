@tool
extends EditorPlugin

const Dock := preload("res://addons/hazo_monuments/dock.gd")
const Placement := preload("res://addons/hazo_monuments/placement.gd")

var dock: Dock
var snap := 0.5
var level := 0.0

var _factory := Callable()
var _label := ""
var _ghost: Node3D
var _ghost_box := AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
var _rot := 0.0
var _ghost_mat: StandardMaterial3D

func _enter_tree() -> void:
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.albedo_color = Color(0.3, 0.85, 1.0, 0.45)
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dock = Dock.new()
	dock.plugin = self
	add_dock(dock)
	scene_changed.connect(_on_scene_changed)

func _exit_tree() -> void:
	stop_placing()
	if dock != null:
		remove_dock(dock)
		dock.queue_free()
		dock = null

func _on_scene_changed(_root: Node) -> void:
	stop_placing()

func monument() -> HazoMonument:
	return EditorInterface.get_edited_scene_root() as HazoMonument

func _handles(object: Object) -> bool:
	return object is Node and monument() != null

func place_scene(path: String) -> void:
	var ps := load(path) as PackedScene
	if ps == null:
		return
	var make := func() -> Node3D:
		var n := ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		n.name = path.get_file().get_basename().to_pascal_case()
		return n
	_start(make, path.get_file().get_basename())

func place_node(label: String, make: Callable) -> void:
	_start(make, label)

func stop_placing() -> void:
	_factory = Callable()
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	if dock != null:
		dock.set_status("")

func _start(make: Callable, label: String) -> void:
	stop_placing()
	var root := monument()
	if root == null:
		dock.set_status("Open a monument scene first (root: HazoMonument).")
		return
	_factory = make
	_label = label
	_ghost = make.call()
	root.add_child(_ghost, false, Node.INTERNAL_MODE_BACK)
	_ghost_box = Placement.box_of(_ghost)
	for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _ghost_mat
	_ghost.rotation_degrees.y = _rot
	EditorInterface.get_selection().clear()
	EditorInterface.edit_node(root)
	_status()

func _status() -> void:
	dock.set_status("Placing %s at level %.2f m.  Click: place   R: turn 90°   Shift+R: 15°   PgUp/PgDn: level   Esc: stop" % [_label, level])

func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if _ghost == null or not is_instance_valid(_ghost):
		return AFTER_GUI_INPUT_PASS
	if event is InputEventMouseMotion:
		_move_ghost(camera, (event as InputEventMouseMotion).position)
		return AFTER_GUI_INPUT_PASS
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_move_ghost(camera, mb.position)
			_commit()
			return AFTER_GUI_INPUT_STOP
		return AFTER_GUI_INPUT_PASS
	if event is InputEventKey and (event as InputEventKey).pressed:
		var k := event as InputEventKey
		match k.keycode:
			KEY_R:
				_rot = fposmod(_rot + (15.0 if k.shift_pressed else 90.0), 360.0)
				_ghost.rotation_degrees.y = _rot
				return AFTER_GUI_INPUT_STOP
			KEY_ESCAPE:
				stop_placing()
				return AFTER_GUI_INPUT_STOP
			KEY_PAGEUP, KEY_PAGEDOWN:
				level += snap if k.keycode == KEY_PAGEUP else -snap
				dock.set_level(level)
				_ghost.position.y = level
				_status()
				return AFTER_GUI_INPUT_STOP
	return AFTER_GUI_INPUT_PASS

func set_level(v: float) -> void:
	level = v
	if _ghost != null:
		_status()

func _move_ghost(camera: Camera3D, screen: Vector2) -> void:
	var root := monument()
	if root == null:
		return
	var pos: Variant = Placement.place(root, camera.project_ray_origin(screen),
			camera.project_ray_normal(screen), _ghost_box, _rot, level, snap, _ghost)
	if pos != null:
		_ghost.position = pos

func _commit() -> void:
	var root := monument()
	if root == null or not _factory.is_valid():
		return
	var node: Node3D = _factory.call()
	node.transform = _ghost.transform
	var ur := get_undo_redo()
	ur.create_action("Place " + _label, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(root, "add_child", node, true)
	ur.add_do_method(node, "set_owner", root)
	ur.add_do_reference(node)
	ur.add_undo_method(root, "remove_child", node)
	ur.commit_action()

func paint_selection(color: Color, texture: Texture2D, scale: float) -> int:
	var pieces: Array[HazoMonumentPiece] = []
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is HazoMonumentPiece:
			pieces.append(n)
		else:
			for c in n.find_children("*", "HazoMonumentPiece", true, false):
				pieces.append(c)
	if pieces.is_empty():
		return 0
	var ur := get_undo_redo()
	ur.create_action("Paint %d piece(s)" % pieces.size())
	for p in pieces:
		ur.add_do_property(p, "paint_color", color)
		ur.add_do_property(p, "paint_texture", texture)
		ur.add_do_property(p, "paint_scale", scale)
		ur.add_undo_property(p, "paint_color", p.paint_color)
		ur.add_undo_property(p, "paint_texture", p.paint_texture)
		ur.add_undo_property(p, "paint_scale", p.paint_scale)
	ur.commit_action()
	return pieces.size()

func selected_paint() -> Array:
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is HazoMonumentPiece:
			var p := n as HazoMonumentPiece
			return [p.paint_color, p.paint_texture, p.paint_scale]
	return []

func new_monument(title: String, size: int) -> String:
	var file := title.to_snake_case().validate_filename()
	if file == "":
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://monuments"))
	var path := "res://monuments/%s.tscn" % file
	if FileAccess.file_exists(path):
		EditorInterface.open_scene_from_path(path)
		return path
	var root := HazoMonument.new()
	root.name = title.to_pascal_case()
	root.title = title
	root.size = size
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	ResourceSaver.save(ps, path)
	EditorInterface.get_resource_filesystem().update_file(path)
	EditorInterface.open_scene_from_path(path)
	return path
