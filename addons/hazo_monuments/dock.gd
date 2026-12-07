@tool
extends EditorDock

const KIT := "res://assets/monument_kit/"
const PAINT_DIR := "res://assets/monument_kit/_paint/"

const SWATCHES := [
	Color(0.62, 0.61, 0.58),
	Color(0.86, 0.85, 0.8),
	Color(0.25, 0.26, 0.27),
	Color(0.55, 0.3, 0.18),
	Color(0.6, 0.28, 0.22),
	Color(0.85, 0.7, 0.15),
	Color(0.35, 0.45, 0.55),
	Color(0.42, 0.45, 0.3),
]

var plugin

var _status: Label
var _pack: OptionButton
var _search: LineEdit
var _list: ItemList
var _snap: SpinBox
var _level: SpinBox
var _color: ColorPickerButton
var _textures: ItemList
var _scale: SpinBox
var _new_dialog: ConfirmationDialog
var _new_name: LineEdit
var _new_size: OptionButton

var _pieces: Array[String] = []
var _tex_paths: Array[String] = []

func _init() -> void:
	title = "Monuments"
	default_slot = DOCK_SLOT_RIGHT_UL
	custom_minimum_size = Vector2(260, 300)

func _ready() -> void:
	var root := VBoxContainer.new()
	add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	var new_btn := Button.new()
	new_btn.text = "New monument…"
	new_btn.pressed.connect(func() -> void: _new_dialog.popup_centered())
	top.add_child(new_btn)
	var stop := Button.new()
	stop.text = "Stop placing"
	stop.pressed.connect(func() -> void: plugin.stop_placing())
	top.add_child(stop)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	root.add_child(_status)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	tabs.add_child(_pieces_tab())
	tabs.add_child(_markers_tab())
	tabs.add_child(_paint_tab())
	_build_new_dialog()
	_scan()

func set_status(text: String) -> void:
	if _status != null:
		_status.text = text

func set_level(v: float) -> void:
	if _level != null:
		_level.set_value_no_signal(v)

func _pieces_tab() -> Control:
	var v := VBoxContainer.new()
	v.name = "Pieces"
	var row := HBoxContainer.new()
	v.add_child(row)
	_pack = OptionButton.new()
	_pack.item_selected.connect(func(_i: int) -> void: _fill_list())
	row.add_child(_pack)
	_search = LineEdit.new()
	_search.placeholder_text = "Search"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_t: String) -> void: _fill_list())
	row.add_child(_search)
	var rescan := Button.new()
	rescan.text = "↻"
	rescan.tooltip_text = "Rescan the kit folder"
	rescan.pressed.connect(_scan)
	row.add_child(rescan)

	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.icon_mode = ItemList.ICON_MODE_TOP
	_list.fixed_icon_size = Vector2i(64, 64)
	_list.fixed_column_width = 84
	_list.max_columns = 0
	_list.max_text_lines = 2
	_list.same_column_width = true
	_list.item_selected.connect(_on_piece)
	v.add_child(_list)

	var grid := GridContainer.new()
	grid.columns = 2
	v.add_child(grid)
	_snap = _spin(grid, "Grid (m)", 0.0, 4.0, 0.125, 0.5)
	_snap.value_changed.connect(func(x: float) -> void: plugin.snap = x)
	_level = _spin(grid, "Level (m)", -50.0, 100.0, 0.125, 0.0)
	_level.value_changed.connect(func(x: float) -> void: plugin.set_level(x))
	return v

func _spin(parent: Control, label: String, lo: float, hi: float, step: float, value: float) -> SpinBox:
	var l := Label.new()
	l.text = label
	parent.add_child(l)
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(s)
	return s

func _scan() -> void:
	_pieces.clear()
	_pack.clear()
	_pack.add_item("All packs")
	var d := DirAccess.open(KIT)
	if d != null:
		var packs := Array(d.get_directories())
		packs.sort()
		for pack: String in packs:
			if pack.begins_with("_"):
				continue
			_pack.add_item(pack)
			var pd := DirAccess.open(KIT + pack)
			var files := Array(pd.get_files())
			files.sort()
			for f: String in files:
				if f.get_extension() == "tscn":
					_pieces.append(KIT + pack + "/" + f)
	_fill_list()
	_fill_textures()

func _fill_list() -> void:
	_list.clear()
	var pack := "" if _pack.selected <= 0 else _pack.get_item_text(_pack.selected)
	var q := _search.text.strip_edges().to_lower()
	var previewer := EditorInterface.get_resource_previewer()
	for path in _pieces:
		if pack != "" and path.get_base_dir().get_file() != pack:
			continue
		var name := path.get_file().get_basename()
		if q != "" and not q in name.to_lower():
			continue
		var i := _list.add_item(name.replace("_", " "))
		_list.set_item_metadata(i, path)
		_list.set_item_tooltip(i, path)
		previewer.queue_resource_preview(path, self, "_on_preview", i)

func _on_preview(path: String, preview: Texture2D, _thumb: Texture2D, index: int) -> void:
	if preview != null and index < _list.item_count and _list.get_item_metadata(index) == path:
		_list.set_item_icon(index, preview)

func _on_piece(i: int) -> void:
	plugin.place_scene(String(_list.get_item_metadata(i)))

func _markers_tab() -> Control:
	var v := VBoxContainer.new()
	v.name = "Markers"
	_section(v, "Points")
	_marker_btn(v, "Loot spawn", func() -> Node3D:
		var m := HazoMonumentMarker.new()
		m.name = "Loot"
		m.kind = HazoMonumentMarker.Kind.LOOT
		return m)
	_marker_btn(v, "Interactable", func() -> Node3D:
		var m := HazoMonumentMarker.new()
		m.name = "Interactable"
		m.kind = HazoMonumentMarker.Kind.INTERACTABLE
		return m)
	_marker_btn(v, "Road link", func() -> Node3D:
		var m := HazoMonumentMarker.new()
		m.name = "RoadLink"
		m.kind = HazoMonumentMarker.Kind.ROAD_LINK
		return m)
	_section(v, "Zones")
	_marker_btn(v, "Radiation zone", func() -> Node3D:
		var z := HazoMonumentZone.new()
		z.name = "Radiation"
		z.kind = HazoMonumentZone.Kind.RADIATION
		return z)
	_marker_btn(v, "No-build zone", func() -> Node3D:
		var z := HazoMonumentZone.new()
		z.name = "NoBuild"
		z.kind = HazoMonumentZone.Kind.NO_BUILD
		return z)
	_section(v, "Floors")
	for kind: String in HazoMonumentFloor.Kind:
		var k: int = HazoMonumentFloor.Kind[kind]
		_marker_btn(v, kind.capitalize(), func() -> Node3D:
			var f := HazoMonumentFloor.new()
			f.name = kind.capitalize().replace(" ", "")
			f.kind = k
			return f)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Size, loot table, strength and the rest are in the Inspector once placed."
	hint.modulate = Color(1, 1, 1, 0.6)
	v.add_child(hint)
	return v

func _section(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	parent.add_child(l)

func _marker_btn(parent: Control, text: String, make: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void: plugin.place_node(text, make))
	parent.add_child(b)

func _paint_tab() -> Control:
	var v := VBoxContainer.new()
	v.name = "Paint"
	_color = ColorPickerButton.new()
	_color.color = SWATCHES[0]
	_color.edit_alpha = false
	_color.custom_minimum_size = Vector2(0, 28)
	v.add_child(_color)
	var sw := HFlowContainer.new()
	v.add_child(sw)
	for c: Color in SWATCHES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 26)
		var style := StyleBoxFlat.new()
		style.bg_color = c
		b.add_theme_stylebox_override("normal", style)
		b.add_theme_stylebox_override("hover", style)
		b.pressed.connect(func() -> void: _color.color = c)
		sw.add_child(b)

	_section(v, "Texture (laid on in world space)")
	_textures = ItemList.new()
	_textures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_textures.icon_mode = ItemList.ICON_MODE_TOP
	_textures.fixed_icon_size = Vector2i(48, 48)
	_textures.max_columns = 0
	_textures.fixed_column_width = 70
	_textures.item_selected.connect(func(i: int) -> void:
		if i > 0:
			_color.color = Color.WHITE)
	v.add_child(_textures)
	var grid := GridContainer.new()
	grid.columns = 2
	v.add_child(grid)
	_scale = _spin(grid, "Texture repeat (m)", 0.25, 16.0, 0.25, 2.0)

	var row := HBoxContainer.new()
	v.add_child(row)
	var apply := Button.new()
	apply.text = "Paint selected"
	apply.pressed.connect(_apply_paint)
	row.add_child(apply)
	var clear := Button.new()
	clear.text = "Clear"
	clear.pressed.connect(func() -> void:
		set_status("Cleared %d piece(s)." % plugin.paint_selection(Color(1, 1, 1, 0), null, 2.0)))
	row.add_child(clear)
	var pick := Button.new()
	pick.text = "Pick"
	pick.tooltip_text = "Take the paint of the selected piece"
	pick.pressed.connect(_pick)
	row.add_child(pick)
	return v

func _fill_textures() -> void:
	_tex_paths.clear()
	_textures.clear()
	_textures.add_item("None")
	_tex_paths.append("")
	var dirs: Array[String] = [PAINT_DIR]
	var d := DirAccess.open(KIT)
	if d != null:
		for pack in d.get_directories():
			dirs.append(KIT + pack + "/textures/")
	for dir in dirs:
		var td := DirAccess.open(dir)
		if td == null:
			continue
		for f in td.get_files():
			if f.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
				var path := dir + f
				var i := _textures.add_item(f.get_basename().left(18))
				_textures.set_item_tooltip(i, path)
				_tex_paths.append(path)
				if ResourceLoader.exists(path):
					_textures.set_item_icon(i, load(path))
	_textures.select(0)

func _apply_paint() -> void:
	var sel := _textures.get_selected_items()
	var path := _tex_paths[sel[0]] if not sel.is_empty() else ""
	var tex: Texture2D = load(path) if path != "" else null
	var n: int = plugin.paint_selection(_color.color, tex, _scale.value)
	set_status("Painted %d piece(s)." % n if n > 0 else "Select pieces (or a node holding pieces) to paint.")

func _pick() -> void:
	var p: Array = plugin.selected_paint()
	if p.is_empty():
		return
	var c: Color = p[0]
	if c.a > 0.0:
		_color.color = Color(c, 1.0)
	var tex: Texture2D = p[1]
	var i := _tex_paths.find(tex.resource_path if tex != null else "")
	_textures.select(maxi(i, 0))
	_scale.value = p[2]

func _build_new_dialog() -> void:
	_new_dialog = ConfirmationDialog.new()
	_new_dialog.title = "New monument"
	var v := VBoxContainer.new()
	_new_dialog.add_child(v)
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "Name (e.g. Water Treatment)"
	v.add_child(_new_name)
	_new_size = OptionButton.new()
	_new_size.add_item("Major site (pad %d m radius)" % int(HazoRoads.MAJOR_RADIUS))
	_new_size.add_item("Minor site (pad %d m radius)" % int(HazoRoads.MINOR_RADIUS))
	v.add_child(_new_size)
	_new_dialog.confirmed.connect(func() -> void:
		var path: String = plugin.new_monument(_new_name.text.strip_edges(), _new_size.selected)
		set_status("Opened " + path if path != "" else "Give it a name."))
	add_child(_new_dialog)
