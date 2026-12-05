class_name HazoInventoryHud
extends CanvasLayer

const BAG_COLUMNS := 6
const TOAST_LIFE := 2.6
const HOT_SLOT := 78.0
const BAG_SLOT := 92.0

var player: HazoPlayer
var icons: HazoItemIcons
var open := false
var selected := 0

var _root: Control
var _overlay: Control
var _backdrop: Control
var _panel: Panel
var _craft: HazoCraftPanel
var _hot_slots: Array[HazoSlot] = []
var _bag_slots: Array[HazoSlot] = []
var _toasts: Array = []
var _last_vs := Vector2.ZERO
var _was_dead := false

static func column_left(vs: Vector2) -> float:
	var u := vs.y / 1080.0
	return vs.x - roundf(16.0 * u) - roundf(HOT_SLOT * u)

func _ready() -> void:
	layer = 4
	icons = HazoItemIcons.new()
	add_child(icons)
	icons.ready_icon.connect(func(_id): _redraw_slots())
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_backdrop = Control.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.set_drag_forwarding(Callable(), _can_drop_ground, _drop_ground)
	_backdrop.visible = false
	_root.add_child(_backdrop)
	_panel = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, 0.92)
	sb.set_corner_radius_all(3)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	_root.add_child(_panel)
	_craft = HazoCraftPanel.new()
	_craft.hud = self
	_craft.visible = false
	_root.add_child(_craft)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_root.add_child(_overlay)
	if player != null:
		player.inventory.changed.connect(_on_changed)
	Net.picked_up.connect(_on_picked)
	_on_changed()

func inventory() -> HazoInventory:
	return player.inventory if player != null and is_instance_valid(player) else null

func _on_changed() -> void:
	var inv := inventory()
	if inv == null:
		return
	if _hot_slots.size() != inv.hotbar.size() or _bag_slots.size() != inv.bag.size():
		_rebuild(inv)
	selected = clampi(selected, 0, maxi(0, inv.hotbar.size() - 1))
	_redraw_slots()
	if _craft != null:
		_craft.refresh()

func _rebuild(inv: HazoInventory) -> void:
	for s in _hot_slots + _bag_slots:
		s.queue_free()
	_hot_slots.clear()
	_bag_slots.clear()
	for i in inv.hotbar.size():
		_hot_slots.append(_make_slot(HazoInventory.Place.HOTBAR, i, _root))
	for i in inv.bag.size():
		_bag_slots.append(_make_slot(HazoInventory.Place.BAG, i, _panel))
	_last_vs = Vector2.ZERO
	_root.move_child(_overlay, -1)

func _make_slot(c: int, i: int, parent: Control) -> HazoSlot:
	var s := HazoSlot.new()
	s.hud = self
	s.container = c
	s.index = i
	parent.add_child(s)
	s.mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	return s

func _layout(vs: Vector2) -> void:
	var u := vs.y / 1080.0
	var margin := roundf(16.0 * u)
	var hs := roundf(HOT_SLOT * u)
	var gap := roundf(8.0 * u)
	for i in _hot_slots.size():
		_hot_slots[i].position = Vector2(vs.x - margin - hs, margin + i * (hs + gap))
		_hot_slots[i].size = Vector2(hs, hs)
	var bs := roundf(BAG_SLOT * u)
	var bgap := roundf(8.0 * u)
	var pad := roundf(16.0 * u)
	var cols := mini(BAG_COLUMNS, maxi(1, _bag_slots.size()))
	var rows := ceili(float(_bag_slots.size()) / cols)
	var grid := Vector2(cols * bs + (cols - 1) * bgap, rows * bs + (rows - 1) * bgap)
	_panel.size = grid + Vector2(pad, pad) * 2.0
	_panel.position = (vs - _panel.size) * 0.5 + Vector2(0, vs.y * 0.12)
	for i in _bag_slots.size():
		_bag_slots[i].position = Vector2(pad + (i % cols) * (bs + bgap),
				pad + (i / cols) * (bs + bgap))
		_bag_slots[i].size = Vector2(bs, bs)
	_craft.layout(u, Rect2(_panel.position, _panel.size))

func _redraw_slots() -> void:
	for i in _hot_slots.size():
		_hot_slots[i].selected = i == selected
		_hot_slots[i].queue_redraw()
	for s in _bag_slots:
		s.queue_redraw()

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if Net.building != null and not Net.building.station_opened.is_connected(open_station):
		Net.building.station_opened.connect(open_station)
	var vs := _root.size
	if vs != _last_vs:
		_last_vs = vs
		_layout(vs)
	var dead := player.is_dead()
	if dead != _was_dead:
		_was_dead = dead
		if dead:
			_set_open(false)
		_root.visible = not dead
	for t in _toasts:
		t["age"] = float(t["age"]) + delta
	_toasts = _toasts.filter(func(t): return float(t["age"]) < TOAST_LIFE)
	_overlay.queue_redraw()

func _draw_overlay() -> void:
	var vs := _overlay.size
	if vs.y < 100.0:
		return
	var u := vs.y / 1080.0
	var font := _overlay.get_theme_default_font()
	_draw_dot(vs, u)
	_draw_prompt(vs, u, font)
	_draw_toasts(vs, u, font)

func _draw_dot(vs: Vector2, u: float) -> void:
	if open or player == null or not is_instance_valid(player) or player.is_dead():
		return
	var c := (vs * 0.5).round()
	_overlay.draw_circle(c, maxf(2.0, 3.2 * u), Color(0, 0, 0, 0.45))
	_overlay.draw_circle(c, maxf(1.2, 2.0 * u), Color(1, 1, 1, 0.9))

func _draw_prompt(vs: Vector2, u: float, font: Font) -> void:
	if open or Net.items == null:
		return
	if Net.items.target.is_empty():
		var bush := Net.use != null and not Net.use.bush_target.is_empty()
		var door := Net.building != null and Net.building.door_target >= 0
		var station := Net.building != null and Net.building.station_target >= 0
		if bush or door or station:
			_draw_key(vs, u, font, "")
		return
	var info := Net.items.target_info()
	if info.is_empty():
		return
	var name := HazoItems.display_name(info["id"])
	if int(info["n"]) > 1:
		name += "  ×%d" % int(info["n"])
	_draw_key(vs, u, font, name)

func _draw_key(vs: Vector2, u: float, font: Font, name: String) -> void:
	var fs := int(roundf(20.0 * u))
	var key := "E"
	var kw := roundf(26.0 * u)
	var tw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var gap := roundf(8.0 * u) if not name.is_empty() else 0.0
	var total := kw + gap + tw
	var at := Vector2(vs.x * 0.5 - total * 0.5, vs.y * 0.5 + roundf(44.0 * u))
	var box := Rect2(at, Vector2(kw, kw))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.35)
	sb.set_border_width_all(maxi(1, int(2.0 * u)))
	sb.border_color = Color(1, 1, 1, 0.8)
	sb.set_corner_radius_all(int(5.0 * u))
	_overlay.draw_style_box(sb, box)
	var base := at.y + kw * 0.5 + fs * 0.36
	_overlay.draw_string(font, Vector2(at.x, base), key, HORIZONTAL_ALIGNMENT_CENTER, kw, fs,
			Color.WHITE)
	if name.is_empty():
		return
	var tp := Vector2(at.x + kw + gap, base)
	_overlay.draw_string_outline(font, tp, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			int(4.0 * u), Color(0, 0, 0, 0.6))
	_overlay.draw_string(font, tp, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

func _draw_toasts(vs: Vector2, u: float, font: Font) -> void:
	var right := column_left(vs) - roundf(12.0 * u)
	var row := roundf(30.0 * u)
	var y := roundf(16.0 * u) + roundf(HOT_SLOT * u) * 0.5 - row * 0.5
	y = maxf(y, roundf(16.0 * u) + roundf(26.0 * u))
	var fs := int(roundf(18.0 * u))
	for i in range(_toasts.size() - 1, -1, -1):
		var t: Dictionary = _toasts[i]
		var age := float(t["age"])
		var a := clampf(age / 0.15, 0.0, 1.0) * clampf((TOAST_LIFE - age) / 0.6, 0.0, 1.0)
		var text := "+%d %s" % [int(t["n"]), HazoItems.display_name(t["id"])]
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tex := icons.icon(t["id"])
		var x := right - tw
		var base := y + row * 0.5 + fs * 0.36
		_overlay.draw_string_outline(font, Vector2(x, base), text, HORIZONTAL_ALIGNMENT_LEFT,
				-1, fs, int(4.0 * u), Color(0, 0, 0, 0.6 * a))
		_overlay.draw_string(font, Vector2(x, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(1, 1, 1, a))
		if tex != null:
			_overlay.draw_texture_rect(tex, Rect2(x - row - roundf(4.0 * u), y, row, row), false,
					Color(1, 1, 1, a))
		y += row

func _on_picked(id: StringName, n: int) -> void:
	for t in _toasts:
		if t["id"] == id and float(t["age"]) < TOAST_LIFE * 0.6:
			t["n"] = int(t["n"]) + n
			t["age"] = minf(float(t["age"]), 0.15)
			return
	_toasts.append({"id": id, "n": n, "age": 0.0})

func _input(event: InputEvent) -> void:
	if Chat.typing or player == null or not is_instance_valid(player) or player.is_dead():
		return
	if event.is_action_pressed(&"inventory"):
		_craft.station_id = -1
		_set_open(not open)
		_last_vs = Vector2.ZERO
		get_viewport().set_input_as_handled()
	elif open and event.is_action_pressed(&"ui_cancel"):
		_set_open(false)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or Chat.typing:
		return
	var n := int(k.physical_keycode) - KEY_1
	if n >= 0 and n < mini(9, _hot_slots.size()):
		selected = n
		Net.select_slot(selected)
		_redraw_slots()
		get_viewport().set_input_as_handled()

func open_station(id: int) -> void:
	if player == null or not is_instance_valid(player) or player.is_dead():
		return
	_craft.station_id = id
	_last_vs = Vector2.ZERO
	_set_open(true)
	_craft.refresh()

func close() -> void:
	_set_open(false)

func relayout() -> void:
	_last_vs = Vector2.ZERO

func _set_open(v: bool) -> void:
	if open == v:
		return
	open = v
	if not v:
		_craft.station_id = -1
	_backdrop.visible = v
	_panel.visible = v
	_craft.visible = v
	if v:
		_craft.refresh()
	for s in _hot_slots + _bag_slots:
		s.mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
	if v:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif player != null and is_instance_valid(player) and not player.is_dead():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_redraw_slots()

func quick_move(c: int, i: int) -> void:
	var inv := inventory()
	if inv == null:
		return
	var s: Dictionary = inv.slots(c)[i]
	var to_c := HazoInventory.Place.BAG if c == HazoInventory.Place.HOTBAR \
			else HazoInventory.Place.HOTBAR
	var to := inv.slots(to_c)
	var best := -1
	for j in to.size():
		if not to[j].is_empty() and to[j]["id"] == s["id"] \
				and int(to[j]["n"]) < HazoItems.max_stack(s["id"]):
			best = j
			break
	if best < 0:
		best = to.find({})
	if best >= 0:
		Net.inventory_move(c, i, to_c, best, 0)

func _can_drop_ground(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("hazo_slot")

func _drop_ground(_at: Vector2, data: Variant) -> void:
	Net.inventory_drop(int(data["c"]), int(data["i"]), 0)
