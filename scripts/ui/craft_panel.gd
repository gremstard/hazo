class_name HazoCraftPanel
extends Control

const LIST_W := 270.0
const PREVIEW_W := 320.0
const ROW := 50.0
const BG := Color(0.05, 0.05, 0.06, 0.92)
const DIM := Color(1, 1, 1, 0.38)
const SHORT := Color(1.0, 0.45, 0.40)

var hud: HazoInventoryHud
var station_id := -1

var _u := 1.0
var _list_panel: Panel
var _scroll: ScrollContainer
var _list: VBoxContainer
var _header: Label
var _preview: Panel
var _view: SubViewport
var _view_box: SubViewportContainer
var _model: MeshInstance3D
var _cam: Camera3D
var _name: Label
var _desc: Label
var _needs: VBoxContainer
var _craft_btn: Button
var _qty: LineEdit
var _x: Label
var _tools: HBoxContainer
var _busy_panel: Panel
var _busy_icon: TextureRect
var _busy_bar: ProgressBar
var _busy_name: Label
var _selected := {}
var _busy := {}
var _close_after := false
var _anim_t := 0.0
var _check_t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_panel = _panel()
	add_child(_list_panel)
	_header = Label.new()
	_header.modulate = Color(1, 1, 1, 0.75)
	_list_panel.add_child(_header)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)

	_preview = _panel()
	add_child(_preview)
	_view_box = SubViewportContainer.new()
	_view_box.stretch = true
	_view_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_child(_view_box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view_box.add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.6
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	_view.add_child(sun)
	_model = MeshInstance3D.new()
	_view.add_child(_model)
	_cam = Camera3D.new()
	_cam.current = true
	_view.add_child(_cam)
	_name = Label.new()
	_preview.add_child(_name)
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.modulate = Color(1, 1, 1, 0.8)
	_preview.add_child(_desc)
	_needs = VBoxContainer.new()
	_preview.add_child(_needs)
	_craft_btn = Button.new()
	_craft_btn.text = "Craft"
	_craft_btn.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
	_craft_btn.gui_input.connect(_on_craft_input)
	_style_button(_craft_btn)
	_preview.add_child(_craft_btn)
	_x = Label.new()
	_x.text = "x"
	_preview.add_child(_x)
	_qty = LineEdit.new()
	_qty.text = "1"
	_qty.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty.max_length = 2
	_qty.text_changed.connect(func(_t): _update_button())
	var qs := StyleBoxFlat.new()
	qs.bg_color = Color(1, 1, 1, 0.08)
	qs.border_color = Color(1, 1, 1, 0.3)
	qs.set_border_width_all(1)
	qs.set_corner_radius_all(3)
	_qty.add_theme_stylebox_override("normal", qs)
	_qty.add_theme_stylebox_override("focus", qs)
	_preview.add_child(_qty)
	_tools = HBoxContainer.new()
	_tools.alignment = BoxContainer.ALIGNMENT_END
	_tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tools)

	_busy_panel = _panel()
	add_child(_busy_panel)
	_busy_icon = TextureRect.new()
	_busy_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_busy_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_busy_panel.add_child(_busy_icon)
	_busy_bar = ProgressBar.new()
	_busy_bar.show_percentage = false
	_busy_bar.max_value = 1.0
	_busy_bar.step = 0.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.85, 0.55)
	fill.set_corner_radius_all(3)
	_busy_bar.add_theme_stylebox_override("background", bg)
	_busy_bar.add_theme_stylebox_override("fill", fill)
	_busy_panel.add_child(_busy_bar)
	_busy_name = Label.new()
	_busy_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_busy_panel.add_child(_busy_name)
	_busy_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_busy_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy_panel.visible = false

	Net.craft_started.connect(_on_started)
	Net.craft_finished.connect(_on_finished)
	if hud != null and hud.icons != null:
		hud.icons.ready_icon.connect(func(_id): _redraw_icons())

func _style_button(b: Button) -> void:
	for state in [["normal", 0.16], ["hover", 0.26], ["pressed", 0.34], ["disabled", 0.05],
			["focus", 0.16]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, state[1])
		sb.border_color = Color(1, 1, 1, 0.0 if state[0] == "disabled" else 0.35)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		b.add_theme_stylebox_override(state[0], sb)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))

func _panel() -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.set_corner_radius_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p

func layout(u: float, area: Rect2, sheet: Rect2) -> void:
	_u = u
	var gap := roundf(10.0 * u)
	var lw := roundf(LIST_W * u)
	var pw := roundf(PREVIEW_W * u)
	if lw + gap + pw > area.size.x:
		var k := area.size.x / (lw + gap + pw)
		lw = roundf(lw * k)
		pw = roundf(pw * k)
	var h := area.size.y
	var top := area.position.y
	position = Vector2.ZERO
	size = get_viewport_rect().size
	var right := area.position.x + lw + gap + pw
	_preview.position = Vector2(right - pw, top)
	_preview.size = Vector2(pw, h)
	_list_panel.position = Vector2(right - pw - gap - lw, top)
	_list_panel.size = Vector2(lw, h)
	var pad := roundf(10.0 * u)
	var fs := int(roundf(17.0 * u))
	_header.add_theme_font_size_override("font_size", int(roundf(15.0 * u)))
	_header.position = Vector2(pad, pad * 0.6)
	var head_h := roundf(24.0 * u) if station_id >= 0 else 0.0
	_scroll.position = Vector2(pad, pad + head_h)
	_scroll.size = Vector2(lw - pad * 2.0, h - pad * 2.0 - head_h)
	_list.add_theme_constant_override("separation", roundf(4.0 * u))
	var tool_s := roundf(30.0 * u)
	_tools.position = Vector2(_preview.position.x + pad, top + pad)
	_tools.size = Vector2(pw - pad * 2.0, tool_s)
	_tools.add_theme_constant_override("separation", roundf(4.0 * u))
	var vs := roundf(minf(pw - pad * 2.0, h * 0.34))
	_view_box.position = Vector2((pw - vs) * 0.5, pad + tool_s * 0.5)
	_view_box.size = Vector2(vs, vs)
	var y := _view_box.position.y + vs + roundf(4.0 * u)
	_name.add_theme_font_size_override("font_size", int(roundf(22.0 * u)))
	_name.position = Vector2(pad, y)
	_name.size = Vector2(pw - pad * 2.0, roundf(30.0 * u))
	y += roundf(32.0 * u)
	_desc.add_theme_font_size_override("font_size", int(roundf(15.0 * u)))
	_desc.position = Vector2(pad, y)
	_desc.size = Vector2(pw - pad * 2.0, roundf(44.0 * u))
	y += roundf(50.0 * u)
	_needs.position = Vector2(pad, y)
	_needs.size = Vector2(pw - pad * 2.0, h - y - roundf(60.0 * u))
	_needs.add_theme_constant_override("separation", roundf(3.0 * u))
	var bh := roundf(40.0 * u)
	var qw := roundf(56.0 * u)
	_craft_btn.add_theme_font_size_override("font_size", fs + 2)
	_craft_btn.position = Vector2(pad, h - pad - bh)
	_craft_btn.size = Vector2(pw - pad * 3.0 - qw - roundf(18.0 * u), bh)
	_x.add_theme_font_size_override("font_size", fs)
	_x.position = Vector2(_craft_btn.position.x + _craft_btn.size.x + roundf(6.0 * u), h - pad - bh * 0.78)
	_qty.add_theme_font_size_override("font_size", fs)
	_qty.position = Vector2(pw - pad - qw, h - pad - bh)
	_qty.size = Vector2(qw, bh)
	_busy_panel.position = sheet.position
	_busy_panel.size = sheet.size
	var icon_s := roundf(minf(sheet.size.y * 0.32, 200.0 * u))
	_busy_icon.size = Vector2.ONE * icon_s
	_busy_icon.position = Vector2((sheet.size.x - icon_s) * 0.5, sheet.size.y * 0.5 - icon_s - roundf(20.0 * u))
	_busy_name.add_theme_font_size_override("font_size", UiKit.px(int(roundf(26.0 * u))))
	_busy_name.position = Vector2(0, sheet.size.y * 0.5 - roundf(4.0 * u))
	_busy_name.size = Vector2(sheet.size.x, roundf(36.0 * u))
	var bw := roundf(sheet.size.x * 0.42)
	_busy_bar.position = Vector2((sheet.size.x - bw) * 0.5, sheet.size.y * 0.5 + roundf(44.0 * u))
	_busy_bar.size = Vector2(bw, roundf(22.0 * u))
	refresh()

func busy() -> bool:
	return not _busy.is_empty()

func at_station() -> int:
	if station_id < 0 or Net.building == null:
		return 0
	return Net.building.station_tier(station_id)

func bench() -> Variant:
	if station_id < 0 or Net.building == null or not Net.building.pieces.has(station_id):
		return null
	var sl: Variant = Net.building.pieces[station_id].get("slots")
	return sl if sl is Array else []

func _speed() -> float:
	var p := hud.player if hud != null else null
	if station_id < 0 or Net.building == null or p == null or not is_instance_valid(p):
		return 1.0
	return maxf(1.0, Net.building.station_speed(p.global_position))

func _entries() -> Array:
	var inv := hud.inventory() if hud != null else null
	if inv == null:
		return []
	var out := []
	for r in HazoCrafting.RECIPES:
		if not HazoCrafting.listed(inv, r, at_station()):
			continue
		out.append({"r": r, "ok": HazoCrafting.missing(inv, r, at_station(), 1, bench()).is_empty()})
	out.sort_custom(func(a, b):
		if a["ok"] != b["ok"]:
			return a["ok"]
		return HazoItems.display_name(a["r"]["out"]) < HazoItems.display_name(b["r"]["out"]))
	return out

func refresh() -> void:
	if _list == null or hud == null:
		return
	_header.visible = station_id >= 0
	if station_id >= 0 and Net.building != null and Net.building.pieces.has(station_id):
		_header.text = HazoItems.display_name(Net.building.pieces[station_id]["type"])
	var entries := _entries()
	for c in _list.get_children():
		c.queue_free()
	for e in entries:
		var row := HazoRecipeRow.new()
		row.panel = self
		row.recipe = e["r"]
		row.ok = e["ok"]
		row.custom_minimum_size = Vector2(0, roundf(ROW * _u))
		_list.add_child(row)
	var keep := false
	for e in entries:
		if not _selected.is_empty() and e["r"]["id"] == _selected["id"]:
			keep = true
	if not keep:
		_selected = entries[0]["r"] if not entries.is_empty() else {}
	_fill_tools()
	_fill_preview()
	_show_state()

func _redraw_icons() -> void:
	for c in _list.get_children():
		c.queue_redraw()
	_fill_tools()
	_fill_preview()

func select(r: Dictionary) -> void:
	_selected = r
	_qty.text = "1"
	_fill_preview()
	for c in _list.get_children():
		c.queue_redraw()

func _fill_tools() -> void:
	for c in _tools.get_children():
		c.queue_free()
	var inv := hud.inventory()
	if inv == null:
		return
	var s := roundf(30.0 * _u)
	for t in HazoCrafting.all_tools():
		if inv.count_of(t) <= 0:
			continue
		var box := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.08)
		sb.border_color = Color(1, 1, 1, 0.35)
		sb.set_border_width_all(maxi(1, int(_u)))
		sb.set_corner_radius_all(int(3.0 * _u))
		box.add_theme_stylebox_override("panel", sb)
		box.custom_minimum_size = Vector2(s, s)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tr := TextureRect.new()
		tr.texture = hud.icons.icon(t)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tr)
		_tools.add_child(box)

func _fill_preview() -> void:
	for c in _needs.get_children():
		c.queue_free()
	var r := _selected
	_preview.visible = not r.is_empty() and _busy.is_empty()
	if r.is_empty():
		return
	var id: StringName = r["out"]
	_name.text = HazoItems.display_name(id) + ("  ×%d" % int(r["n"]) if int(r["n"]) > 1 else "")
	for also in r.get("also", {}):
		_name.text += " + " + HazoItems.display_name(also)
	_desc.text = HazoItems.description(id)
	var look := HazoItems.look(id)
	_model.mesh = look.get("mesh")
	if not look.is_empty():
		var ab: AABB = look["aabb"]
		var rad := maxf(ab.size.length() * 0.5, 0.001)
		_model.position = -ab.get_center()
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = rad * 2.1
		_cam.near = rad * 0.05
		_cam.far = rad * 20.0
		_cam.position = Vector3(0, 0.45, 1.0).normalized() * rad * 4.0
		_cam.look_at(Vector3.ZERO)
	var inv := hud.inventory()
	var times := _times()
	var fs := int(roundf(16.0 * _u))
	for need in r["in"]:
		var want := int(r["in"][need]) * times
		var have := HazoCrafting.have(inv, need) if inv != null else 0
		_needs.add_child(_need_row(need, "%s   %d / %d" % [HazoItems.display_name(need), have, want],
				have >= want, fs))
	var b: Variant = bench()
	for t in r.get("tools", []):
		var have_t := inv != null and HazoCrafting.has_tool(inv, t)
		var where := "  (kept)"
		if b is Array:
			have_t = HazoCrafting.in_bench(b, t) or (HazoCrafting.needs_tier(r) == 0 and have_t)
			if HazoCrafting.needs_tier(r) > 0:
				where = "  (in the bench)"
		_needs.add_child(_need_row(t, HazoItems.display_name(t) + where, have_t, fs))
	_update_button()

func _need_row(id: StringName, text: String, ok: bool, fs: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundf(8.0 * _u))
	var tr := TextureRect.new()
	tr.texture = hud.icons.icon(id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2.ONE * roundf(26.0 * _u)
	row.add_child(tr)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.modulate = Color.WHITE if ok else SHORT
	row.add_child(l)
	return row

func _times() -> int:
	return clampi(_qty.text.to_int(), 1, 50) if _qty.text.is_valid_int() else 1

func _update_button() -> void:
	var inv := hud.inventory() if hud != null else null
	var ok := inv != null and not _selected.is_empty() and _busy.is_empty() \
			and HazoCrafting.missing(inv, _selected, at_station(), _times(), bench()).is_empty()
	_craft_btn.disabled = not ok

func _on_craft_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.pressed or _craft_btn.disabled:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
		_close_after = mb.button_index == MOUSE_BUTTON_RIGHT
		Net.craft(_selected["id"], _times(), station_id)
		accept_event()

func _on_started(id: String, times: int, secs: float) -> void:
	_busy = {"id": id, "start": Time.get_ticks_msec() / 1000.0, "secs": maxf(secs, 0.05)}
	var r := HazoCrafting.recipe(id)
	_busy_icon.texture = hud.icons.icon(r.get("out", &""))
	_busy_name.text = HazoItems.display_name(r.get("out", &"")) + ("  ×%d" % (times * int(r.get("n", 1)))
			if times * int(r.get("n", 1)) > 1 else "")
	_busy_bar.value = 0.0
	_show_state()

func _on_finished(_id: String, made: int) -> void:
	var was_busy := not _busy.is_empty()
	_busy = {}
	if made > 0:
		UiSounds.play("crafted")
	if was_busy and made > 0 and _close_after and hud != null:
		_close_after = false
		hud.close()
		return
	_close_after = false
	_show_state()
	refresh()

func _show_state() -> void:
	var busy := not _busy.is_empty()
	_busy_panel.visible = busy
	_list_panel.visible = not busy
	_preview.visible = not busy and not _selected.is_empty()
	_tools.visible = not busy
	_update_button()

func _process(delta: float) -> void:
	if not visible:
		return
	if not _busy.is_empty():
		var k := (Time.get_ticks_msec() / 1000.0 - float(_busy["start"])) / float(_busy["secs"])
		_busy_bar.value = clampf(k, 0.0, 1.0)
		_anim_t -= delta
		if _anim_t <= 0.0 and hud.player != null and is_instance_valid(hud.player) \
				and hud.player.held != null:
			_anim_t = 0.5
			hud.player.held._play("craft")
	if _model.mesh != null:
		_model.rotate_y(delta * 0.8)
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.4
	if station_id >= 0:
		var p := hud.player
		if p == null or not is_instance_valid(p) or Net.building == null \
				or not Net.building.station_in_reach(station_id, p.global_position):
			station_id = -1
			hud.relayout()

class HazoRecipeRow extends Control:
	var panel: HazoCraftPanel
	var recipe: Dictionary
	var ok := true
	var _hover := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			panel.select(recipe)
			accept_event()

	func _draw() -> void:
		if panel == null or panel.hud == null:
			return
		var u := panel._u
		var chosen: bool = not panel._selected.is_empty() and panel._selected["id"] == recipe["id"]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.16 if chosen else (0.08 if _hover else 0.03))
		sb.set_corner_radius_all(int(3.0 * u))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var a := 1.0 if ok else DIM.a
		var s := size.y - 8.0 * u
		var tex := panel.hud.icons.icon(recipe["out"])
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2(4.0 * u, 4.0 * u), Vector2(s, s)), false, Color(1, 1, 1, a))
		var font := get_theme_default_font()
		var title := HazoItems.display_name(recipe["out"])
		if int(recipe["n"]) > 1:
			title += "  ×%d" % int(recipe["n"])
		for also in recipe.get("also", {}):
			title += " + " + HazoItems.display_name(also)
		var x := s + 12.0 * u
		var fs := int(17.0 * u)
		var room := size.x - x - 6.0 * u
		while fs > int(11.0 * u) and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		var from := _from_text()
		var y := size.y * 0.5 + fs * 0.36 - (7.0 * u if from != "" else 0.0)
		draw_string(font, Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - x, fs, Color(1, 1, 1, a))
		if from != "":
			draw_string(font, Vector2(x, y + 16.0 * u), from, HORIZONTAL_ALIGNMENT_LEFT, size.x - x,
					int(13.0 * u), Color(1, 1, 1, a * 0.6))

	func _from_text() -> String:
		var n := 0
		for r in HazoCrafting.RECIPES:
			if r["out"] == recipe["out"]:
				n += 1
		if n <= 1:
			return ""
		var first: StringName = recipe["in"].keys()[0]
		return "from " + HazoItems.display_name(first)
