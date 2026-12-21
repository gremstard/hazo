class_name HazoInventoryHud
extends CanvasLayer

const BAG_COLUMNS := 6
const TOAST_LIFE := 2.6
const HOT_SLOT := 78.0
const BAG_SLOT := 84.0
const GEAR_SLOT := 64.0
const CRAFT_W := 600.0
const CHAR_W := 250.0
const INFO_H := 196.0

static var current: HazoInventoryHud

var player: HazoPlayer
var icons: HazoItemIcons
var open := false
var selected := 0

var _root: Control
var _overlay: Control
var _backdrop: Control
var _sheet: Panel
var _close: Button
var _panel: Control
var _craft: HazoCraftPanel
var _info: Panel
var _info_view: HazoModelView
var _info_name: Label
var _name_box: LineEdit
var _name_key := ""
var _writing := false
var _lever: Button
var _lever_at := -10.0
var _book: HazoAlloyBook
var _book_known := -1
var _info_text: Label
var _sack_title: Label
var _char: HazoCharacterView
var _hot_slots: Array[HazoSlot] = []
var _bag_slots: Array[HazoSlot] = []
var _gear_slots: Array[HazoSlot] = []
var mode := "inv"
var _sack_slots: Array[HazoSlot] = []
var _toasts: Array = []
var _last_vs := Vector2.ZERO
var _was_dead := false
var _was_busy := false
var _info_at: Array = []
var _sack_at: Array = []
var _sack_from_hand := false
var _hover: HazoSlot
var _open_c := -1
var _menu: PopupMenu
var _menu_acts: Array[Callable] = []
var body_id := -1
var ext_kind := ""
var ext_id: Variant = null
var _ext_title := ""
var _take_all: Button
var _lock: Button

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

static func column_left(vs: Vector2) -> float:
	var u := vs.y / 1080.0
	return vs.x - roundf(16.0 * u) - roundf(HOT_SLOT * u)

func _ready() -> void:
	layer = 4
	icons = HazoItemIcons.new()
	add_child(icons)
	icons.ready_icon.connect(func(_id): _redraw_slots())
	icons.prewarm()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_backdrop = Control.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.set_drag_forwarding(Callable(), _can_drop_ground, _drop_ground)
	_backdrop.gui_input.connect(_on_sheet_input)
	_backdrop.visible = false
	_root.add_child(_backdrop)
	_sheet = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.035, 0.04, 0.94)
	sb.border_color = Color(1, 1, 1, 0.1)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	_sheet.add_theme_stylebox_override("panel", sb)
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.gui_input.connect(_on_sheet_input)
	_sheet.visible = false
	_root.add_child(_sheet)
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_panel)
	_info = Panel.new()
	var ib := StyleBoxFlat.new()
	ib.bg_color = Color(1, 1, 1, 0.04)
	ib.set_corner_radius_all(3)
	_info.add_theme_stylebox_override("panel", ib)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_info)
	_info_view = HazoModelView.new()
	_info.add_child(_info_view)
	_info_name = Label.new()
	_info.add_child(_info_name)
	_info_text = Label.new()
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_text.modulate = Color(1, 1, 1, 0.8)
	_info.add_child(_info_text)
	_name_box = LineEdit.new()
	_name_box.placeholder_text = "name this metal"
	_name_box.max_length = 20
	_name_box.visible = false
	_name_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_name_box.text_submitted.connect(func(t: String) -> void:
		if _writing and not _info_at.is_empty() and HazoWriting.clean_text(t) != "":
			Net.write_note(int(_info_at[0]), int(_info_at[1]), t)
		elif _name_key != "" and HazoAlloys.clean_name(t) != "":
			Net.name_alloy(_name_key, t)
		_name_box.text = ""
		_name_box.release_focus())
	_info.add_child(_name_box)
	_sack_title = Label.new()
	_info.add_child(_sack_title)
	_take_all = Button.new()
	_take_all.text = "Take all  F"
	_take_all.focus_mode = Control.FOCUS_NONE
	_take_all.pressed.connect(_on_take_all)
	_take_all.visible = false
	_info.add_child(_take_all)
	_lock = Button.new()
	_lock.focus_mode = Control.FOCUS_NONE
	_lock.visible = false
	_lock.pressed.connect(func() -> void:
		if ext_kind == "fire" and ext_id != null:
			Net.lock_container(int(ext_id)))
	_lock.draw.connect(_draw_lock)
	_info.add_child(_lock)
	_lever = Button.new()
	_lever.focus_mode = Control.FOCUS_NONE
	_lever.visible = false
	_lever.pressed.connect(func() -> void:
		if ext_kind == "fire" and ext_id != null:
			_lever_at = Time.get_ticks_msec() / 1000.0
			_lever.queue_redraw()
			Net.pull_lever(int(ext_id))
			get_tree().create_timer(0.35).timeout.connect(_lever.queue_redraw))
	_lever.draw.connect(_draw_lever)
	_info.add_child(_lever)
	_char = HazoCharacterView.new()
	_sheet.add_child(_char)
	_craft = HazoCraftPanel.new()
	_craft.hud = self
	_craft.visible = false
	_root.add_child(_craft)
	_close = Button.new()
	_close.text = "X"
	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(_on_close)
	_close.visible = false
	_root.add_child(_close)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_root.add_child(_overlay)
	if player != null:
		player.inventory.changed.connect(_on_changed)
	Net.picked_up.connect(_on_picked)
	_on_changed()
	_show_info_area()

func inventory() -> HazoInventory:
	return player.inventory if player != null and is_instance_valid(player) else null

func _on_changed() -> void:
	var inv := inventory()
	if inv == null:
		return
	if _hot_slots.size() != inv.hotbar.size() or _bag_slots.size() != inv.bag.size():
		_rebuild(inv)
	if _gear_slots.size() != inv.gear.size():
		_rebuild_gear(inv)
	if not _sack_at.is_empty() and inv.slots(HazoInventory.sack_container(_sack_at[0], _sack_at[1])).is_empty():
		_set_sack([])
	elif _open_c >= 0 and inv.slots(_open_c).size() != _sack_slots.size():
		_show_container(_open_c)
	selected = clampi(selected, 0, maxi(0, inv.hotbar.size() - 1))
	_redraw_slots()
	_show_info_area()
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

func _rebuild_gear(inv: HazoInventory) -> void:
	for g in _gear_slots:
		g.queue_free()
	_gear_slots.clear()
	for i in inv.gear.size():
		var g := _make_slot(HazoInventory.Place.GEAR, i, _sheet)
		g.hint = "wear" if i == inv.gear.size() - 1 else ""
		g.visible = open and not _was_busy
		_gear_slots.append(g)
	_last_vs = Vector2.ZERO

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
	_root.move_child(_close, -1)
	_root.move_child(_overlay, -1)
	if not open:
		for i in _hot_slots.size():
			_hot_slots[i].position = Vector2(vs.x - margin - hs, margin + i * (hs + gap))
			_hot_slots[i].size = Vector2(hs, hs)
		return
	var pad := roundf(16.0 * u)
	var col := roundf(18.0 * u)
	var bs := roundf(BAG_SLOT * u)
	var gs := roundf(GEAR_SLOT * u)
	var cw := roundf(CRAFT_W * u)
	var mid_w := BAG_COLUMNS * bs + (BAG_COLUMNS - 1) * gap
	var char_w := roundf(CHAR_W * u)
	var top_bar := roundf(34.0 * u)
	var info_h := roundf(INFO_H * u)
	var rows := maxi(1, ceili(float(_bag_slots.size()) / BAG_COLUMNS))
	var mid_h := info_h + col + bs + col + rows * bs + (rows - 1) * gap
	var gear_h := _gear_slots.size() * gs + (_gear_slots.size() - 1) * roundf(6.0 * u)
	var show_craft := mode != "inv"
	var show_mid := mode != "craft"
	var show_right := mode == "inv"
	var inner_h := maxf(maxf(mid_h if show_mid else 0.0, gear_h if show_right else 0.0), roundf(560.0 * u))
	var right_w := col + char_w + roundf(8.0 * u) + gs
	var w := pad + (cw + (col if show_mid else 0.0) if show_craft else 0.0) \
			+ (mid_w if show_mid else 0.0) + (right_w if show_right else 0.0) + pad
	var h := top_bar + inner_h + pad
	var left_edge := roundf(84.0 * u)
	var room := vs.x - left_edge - margin
	if w > room and show_craft:
		var was := cw
		cw = maxf(cw - (w - room), roundf(380.0 * u))
		w -= was - cw
	_sheet.size = Vector2(w, h)
	_sheet.position = Vector2(left_edge + maxf(0.0, (room - w) * 0.5), maxf(margin, (vs.y - h) * 0.5 + roundf(30.0 * u)))
	var x := pad
	var y := top_bar
	if show_craft:
		_craft.layout(u, Rect2(_sheet.position + Vector2(x, y), Vector2(cw, inner_h)),
				Rect2(_sheet.position, _sheet.size))
		x += cw + col
	if not show_mid:
		for i in _hot_slots.size():
			_hot_slots[i].position = Vector2(vs.x - margin - hs, margin + i * (hs + gap))
			_hot_slots[i].size = Vector2(hs, hs)
	_info.position = Vector2(x, y)
	_info.size = Vector2(mid_w, info_h)
	_layout_info(u, Vector2(mid_w, info_h), bs, gap)
	var hot_y := y + info_h + col
	if show_mid:
		for i in _hot_slots.size():
			_hot_slots[i].position = _sheet.position + Vector2(x + i * (bs + gap), hot_y)
			_hot_slots[i].size = Vector2(bs, bs)
	_panel.position = Vector2(x, hot_y + bs + col)
	_panel.size = Vector2(mid_w, rows * bs + (rows - 1) * gap)
	for i in _bag_slots.size():
		_bag_slots[i].position = Vector2((i % BAG_COLUMNS) * (bs + gap), (i / BAG_COLUMNS) * (bs + gap))
		_bag_slots[i].size = Vector2(bs, bs)
	x += mid_w + col
	if not show_right:
		x -= col
	_char.position = Vector2(x, y)
	_char.size = Vector2(char_w, inner_h)
	var gx := x + char_w + roundf(8.0 * u)
	var gy := y + maxf(0.0, (inner_h - gear_h) * 0.5)
	for i in _gear_slots.size():
		_gear_slots[i].position = Vector2(gx, gy + i * (gs + roundf(6.0 * u)))
		_gear_slots[i].size = Vector2(gs, gs)
	var xs := roundf(28.0 * u)
	_close.add_theme_font_size_override("font_size", UiKit.px(int(roundf(18.0 * u))))
	_close.size = Vector2(xs, xs)
	_close.position = _sheet.position + Vector2(w - xs - roundf(6.0 * u), roundf(5.0 * u))

func _layout_info(u: float, sz: Vector2, bs: float, gap: float) -> void:
	var pad := roundf(12.0 * u)
	var vsz := sz.y - pad * 2.0
	_info_view.position = Vector2(pad, pad)
	_info_view.size = Vector2(vsz, vsz)
	var tx := pad * 2.0 + vsz
	_info_name.add_theme_font_size_override("font_size", UiKit.px(int(roundf(24.0 * u))))
	_info_name.position = Vector2(tx, pad)
	_info_name.size = Vector2(sz.x - tx - pad, roundf(32.0 * u))
	_name_box.add_theme_font_size_override("font_size", int(roundf(15.0 * u)))
	_name_box.position = Vector2(tx, pad + roundf(34.0 * u))
	_name_box.size = Vector2(minf(roundf(220.0 * u), sz.x - tx - pad), roundf(28.0 * u))
	_info_text.add_theme_font_size_override("font_size", int(roundf(15.0 * u)))
	_info_text.position = Vector2(tx, pad + roundf(38.0 * u))
	_info_text.size = Vector2(sz.x - tx - pad, sz.y - pad * 2.0 - roundf(38.0 * u))
	_sack_title.add_theme_font_size_override("font_size", int(roundf(17.0 * u)))
	_sack_title.position = Vector2(pad, roundf(6.0 * u))
	_sack_title.size = Vector2(sz.x - pad * 2.0, roundf(24.0 * u))
	_take_all.add_theme_font_size_override("font_size", int(roundf(14.0 * u)))
	_take_all.size = Vector2(roundf(110.0 * u), roundf(24.0 * u))
	_take_all.position = Vector2(sz.x - pad - _take_all.size.x, roundf(5.0 * u))
	_lock.size = Vector2(roundf(24.0 * u), roundf(24.0 * u))
	_lock.position = _take_all.position - Vector2(_lock.size.x + roundf(6.0 * u), 0.0)
	_lever.size = Vector2(roundf(44.0 * u), roundf(sz.y - 44.0 * u))
	_lever.position = Vector2(sz.x - pad - _lever.size.x, roundf(36.0 * u))
	var top := roundf(34.0 * u)
	var n := _sack_slots.size()
	var ss := 0.0
	var per_row := maxi(1, n)
	var wide := sz.x - ((_lever.size.x + pad) if _open_stamper() else 0.0)
	for rows in range(1, 7):
		var cols := maxi(1, ceili(float(n) / rows))
		var fit := minf(minf(bs, floorf((wide - pad * 2.0 - (cols - 1) * gap) / cols)),
				floorf((sz.y - top - roundf(6.0 * u) - (rows - 1) * gap) / rows))
		if fit > ss:
			ss = fit
			per_row = cols
	var ox := (wide - (per_row * ss + (per_row - 1) * gap)) * 0.5
	for i in n:
		_sack_slots[i].position = Vector2(ox + (i % per_row) * (ss + gap),
				top + (i / per_row) * (ss + gap))
		_sack_slots[i].size = Vector2(ss, ss)

func _redraw_slots() -> void:
	for i in _hot_slots.size():
		_hot_slots[i].selected = i == selected
		_hot_slots[i].queue_redraw()
	for s in _bag_slots + _gear_slots + _sack_slots:
		s.queue_redraw()

func show_info(c: int, i: int) -> void:
	if body_id >= 0:
		return
	_info_at = [c, i]
	if not _sack_at.is_empty():
		_set_sack([])
	_show_info_area()

func _show_info_area() -> void:
	if _info == null:
		return
	var sack := _open_c >= 0
	_sack_title.visible = sack
	_take_all.visible = sack
	_lock.visible = sack and _my_storage() != null
	_lock.queue_redraw()
	_lever.visible = sack and _open_stamper()
	_lever.queue_redraw()
	for s in _sack_slots:
		s.visible = sack
	var inv := inventory()
	var s: Dictionary = {}
	if not sack and inv != null and not _info_at.is_empty():
		var a := inv.slots(int(_info_at[0]))
		var i := int(_info_at[1])
		s = a[i] if i < a.size() else {}
	var has := not s.is_empty()
	_info_view.visible = has and not sack
	_info_name.visible = not sack
	_info_text.visible = not sack
	if sack and body_id >= 0:
		_sack_title.text = Net.bodies.bodies[body_id]["name"] \
				if Net.bodies != null and Net.bodies.bodies.has(body_id) else ""
		return
	if sack and _open_c == HazoInventory.EXTERNAL:
		_sack_title.text = _ext_title
		return
	if sack:
		var sa := inv.slots(int(_sack_at[0])) if inv != null else []
		var si := int(_sack_at[1])
		_sack_title.text = HazoItems.display_name(sa[si]["id"]) if si < sa.size() and not sa[si].is_empty() else ""
		return
	if not has:
		_info_name.text = ""
		_info_text.text = ""
		_info_view.show_item(&"")
		return
	_info_view.show_item(s["id"])
	_info_view.modulate = Color(1, 1, 1)
	var tk := HazoStamping.tint_key(s)
	if tk != "":
		_info_view.modulate = HazoAlloys.color(tk, Net.alloys.seed).lightened(0.15)
	_info_name.text = slot_title(s) + ("  ×%s" % HazoItems.count_text(int(s["n"]))
			if int(s["n"]) > 1 else "")
	var lines := slot_lines(s)
	_name_key = str(s.get("m", "")) if s["id"] == &"ingot" and Net.alloys.to_name.has(str(s.get("m", ""))) else ""
	_writing = _name_key == "" and s["id"] == &"paper" and int(_info_at[0]) <= HazoInventory.Place.BAG \
			and HazoWriting.can_write(inv)
	_name_box.placeholder_text = "write on it" if _writing else "name this metal"
	_name_box.max_length = HazoWriting.MAX_TEXT if _writing else 20
	_name_box.visible = _name_key != "" or _writing
	if _name_box.visible:
		lines.insert(0, "")
	_info_text.text = "\n".join(lines)

func _watch_book() -> void:
	if _book == Net.alloys:
		return
	_book = Net.alloys
	_book_known = _book.mine.size()
	_book.changed.connect(func() -> void:
		if _book.views > 1 and _book.mine.size() > _book_known:
			UiSounds.play("crafted")
		_book_known = _book.mine.size()
		_show_info_area()
		_redraw_slots())

static func slot_title(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	var key := str(s.get("m", ""))
	if s["id"] == &"ingot" and HazoAlloys.is_key(key):
		var n := Net.alloys.my_name(key)
		return (n if n != "" else "Unknown") + " Ingot"
	if s["id"] == &"recipe_note" and HazoAlloys.is_key(key):
		var n := Net.alloys.my_name(key)
		return "Recipe: " + (n if n != "" else "Unknown metal") if Net.alloys.i_know(key) \
				else "Written Recipe Note"
	if s["id"] == &"molten_metal" and HazoAlloys.is_key(key):
		return "Molten " + metal_name(key)
	if s["id"] == &"metal_pellets" and key != "":
		return metal_name(HazoStamping.jacket_of(key)) + " Pellets"
	return HazoItems.display_name(s["id"])

static func metal_name(key: String) -> String:
	if key == "scrap" or key == "":
		return "Scrap"
	var n := Net.alloys.my_name(key)
	return n if n != "" else "Unknown"

static func slot_lines(s: Dictionary) -> PackedStringArray:
	var key := str(s.get("m", ""))
	if s["id"] == &"ingot" and HazoAlloys.is_key(key):
		return HazoAlloys.info_lines(key, Net.alloys.mine, Net.alloys.seed)
	if s["id"] == &"recipe_note" and HazoAlloys.is_key(key):
		if not Net.alloys.i_know(key):
			return PackedStringArray(["An alloy's recipe. Left click with it in hand to read it."])
		return PackedStringArray([HazoAlloys.recipe_text(key) + ".",
				"Give it to someone to teach them the name."])
	if HazoGuns.is_gun(s["id"]) or HazoGuns.is_mag(s["id"]):
		var lines := info_lines(s["id"])
		lines.insert(mini(1, lines.size()), HazoGuns.info(s))
		return lines
	if s["id"] == &"note":
		return PackedStringArray(["\"" + str(s.get("t", "")) + "\""])
	var lines := info_lines(s["id"])
	if key == "":
		return lines
	var extra := PackedStringArray()
	if key.contains("/"):
		extra.append("%s in %s." % [metal_name(HazoStamping.core_of(key)), metal_name(HazoStamping.jacket_of(key))])
		var st := HazoStamping.round_stats(s["id"], key, Net.alloys.seed)
		if s["id"] in [&"defense_rounds", &"assault_rounds"] and not st.is_empty():
			extra.append("Hits x%.2f  ·  pierces %d%%  ·  speed x%.2f" % [st["dmg"], roundi(float(st["pierce"]) * 100.0), st["speed"]])
	elif HazoStamping.OF_METAL.has(s["id"]):
		extra.append(metal_name(key) + ".")
	elif HazoAlloys.is_key(key) and (HazoWear.wears(s["id"]) or HazoBench.is_anvil(s["id"])):
		extra.append(metal_name(key) + ":  " + HazoCast.info_line(key, Net.alloys.seed))
	elif key == "scrap" and HazoWear.wears(s["id"]):
		extra.append("Scrap.")
	for i in extra.size():
		lines.insert(mini(1 + i, lines.size()), extra[i])
	return lines

static func info_lines(id: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	var d := HazoItems.description(id)
	if d != "":
		out.append(d)
	var def := HazoItems.def(id)
	var wear := HazoItems.wear(id)
	if wear != "":
		var gives := PackedStringArray()
		if int(def.get("bag", 0)) > 0:
			gives.append("+%d bag" % int(def["bag"]))
		if int(def.get("hotbar", 0)) > 0:
			gives.append("+%d hotbar" % int(def["hotbar"]))
		if float(def.get("armor", 0.0)) > 0.0:
			gives.append("-%d%% from hits" % roundi(float(def["armor"]) * 100.0))
		out.append("Worn: %s, %s%s" % [wear, HazoItems.LAYERS[HazoItems.layer(id)],
				("  (" + ", ".join(gives) + ")") if not gives.is_empty() else ""])
	if HazoItems.holds(id) > 0:
		out.append("Holds %d slots" % HazoItems.holds(id))
	var use: Dictionary = def.get("use", {}).get("primary", {})
	if str(use.get("act", "")) in ["eat", "drink"]:
		var parts := PackedStringArray()
		for k in [["food", "food"], ["water", "water"], ["hp", "health"]]:
			if float(use.get(k[0], 0.0)) > 0.0:
				parts.append("+%d %s" % [roundi(float(use[k[0]])), k[1]])
		if not parts.is_empty():
			out.append(", ".join(parts))
	if HazoItems.max_stack(id) > 1:
		out.append("Stacks to %s" % HazoItems.count_text(HazoItems.max_stack(id)))
	return out

func toggle_sack(c: int, i: int) -> void:
	if c > HazoInventory.Place.BAG:
		return
	if is_open_sack(c, i):
		_set_sack([])
	else:
		_sack_from_hand = false
		_set_sack([c, i])

func is_open_sack(c: int, i: int) -> bool:
	return not _sack_at.is_empty() and int(_sack_at[0]) == c and int(_sack_at[1]) == i

func open_sack_in_hand(slot: int) -> void:
	if open and is_open_sack(HazoInventory.Place.HOTBAR, slot):
		_set_open(false)
		return
	_set_open(true)
	_sack_from_hand = true
	_set_sack([HazoInventory.Place.HOTBAR, slot])

func _set_sack(at: Array) -> void:
	if not at.is_empty():
		close_body()
	_sack_at = at
	_show_container(HazoInventory.sack_container(int(at[0]), int(at[1])) if not at.is_empty() else -1)

func _show_container(c: int) -> void:
	_open_c = c
	for s in _sack_slots:
		s.queue_free()
	_sack_slots.clear()
	var inv := inventory()
	if c >= 0 and inv != null:
		for i in inv.slots(c).size():
			_sack_slots.append(_make_slot(c, i, _info))
	if c == HazoInventory.EXTERNAL:
		_ext_hints()
	_last_vs = Vector2.ZERO
	_show_info_area()
	_redraw_slots()

func open_external(kind: String, id: Variant, slots: Array, title: String) -> void:
	var inv := inventory()
	if inv == null or player.is_dead():
		return
	if mode == "craft":
		set_mode("inv")
	_set_open(true)
	if not _sack_at.is_empty():
		_sack_at = []
	ext_kind = kind
	ext_id = id
	_ext_title = title
	body_id = int(id) if kind == "body" else -1
	inv.external = slots
	inv.external_rule = Callable()
	if kind == "fire" and Net.building != null and Net.building.pieces.has(int(id)):
		var type: StringName = Net.building.pieces[int(id)]["type"]
		inv.external_rule = func(i: int, item: StringName) -> bool:
			return HazoBuilding.container_accepts(type, i, item)
	elif kind == "loot":
		inv.external_rule = func(_i: int, _item: StringName) -> bool: return false
	Net.loot_open(id, kind)
	_show_container(HazoInventory.EXTERNAL)
	_ext_hints()

func open_body(id: int, slots: Array) -> void:
	open_external("body", id, slots, "")

func open_fire(id: int) -> void:
	if Net.building == null or not Net.building.pieces.has(id):
		return
	var p: Dictionary = Net.building.pieces[id]
	open_external("fire", id, p.get("slots", []), HazoItems.display_name(p["type"]))

func _ext_hints() -> void:
	var hints := []
	var ghosts := []
	if ext_kind == "fire" and Net.building != null and Net.building.pieces.has(int(ext_id)):
		var type: StringName = Net.building.pieces[int(ext_id)]["type"]
		hints = HazoBuilding.container_hints(type)
		ghosts = HazoBuilding.container_ghosts(type)
	for i in _sack_slots.size():
		_sack_slots[i].hint = str(hints[i]) if i < hints.size() else ""
		_sack_slots[i].ghost = StringName(ghosts[i]) if i < ghosts.size() else &""

func external_updated(kind: String, id: Variant, slots: Array) -> void:
	var inv := inventory()
	if inv == null or ext_kind != kind or ext_id == null or str(ext_id) != str(id):
		return
	inv.external = slots
	inv.changed.emit()

func body_updated(slots: Array) -> void:
	external_updated("body", body_id, slots)

func loot_updated(key: String, slots: Array) -> void:
	external_updated("loot", key, slots)

func _my_storage() -> Variant:
	if ext_kind != "fire" or ext_id == null or Net.building == null \
			or not Net.building.pieces.has(int(ext_id)):
		return null
	var p: Dictionary = Net.building.pieces[int(ext_id)]
	var me := HazoWorldSave.player_name(multiplayer.get_unique_id())
	if not HazoStorage.is_storage(p["type"]) or me.is_empty() or str(p.get("owner", "")) != me:
		return null
	return p

func _open_stamper() -> bool:
	return ext_kind == "fire" and ext_id != null and Net.building != null \
			and Net.building.pieces.has(int(ext_id)) \
			and HazoStamping.is_stamper(Net.building.pieces[int(ext_id)]["type"])

func _draw_lever() -> void:
	if not _lever.visible:
		return
	var r := _lever.size
	var pulled := Time.get_ticks_msec() / 1000.0 - _lever_at < 0.3
	var pivot := Vector2(r.x * 0.5, r.y * 0.85)
	var tip := pivot + (Vector2(r.x * 0.4, -r.y * 0.12) if pulled else Vector2(-r.x * 0.08, -r.y * 0.72))
	var col := Color(1, 1, 1, 0.8 if _lever.is_hovered() else 0.55)
	_lever.draw_line(pivot, tip, col, maxf(2.0, r.x * 0.12))
	_lever.draw_circle(tip, r.x * 0.2, HazoScrap.C_GRIP.lightened(0.3))
	_lever.draw_circle(pivot, r.x * 0.16, col)

func _draw_lock() -> void:
	var p: Variant = _my_storage()
	if p == null:
		return
	var locked := bool((p as Dictionary).get("locked", false))
	var r := _lock.size
	var col := HazoStorage.C_LOCK if locked else Color(1, 1, 1, 0.75)
	var bw := r.x * 0.5
	var bh := r.y * 0.36
	var body := Rect2(Vector2((r.x - bw) * 0.5, r.y * 0.5), Vector2(bw, bh))
	_lock.draw_rect(body, col)
	var sw := bw * 0.62
	var cx := r.x * 0.5
	var top := r.y * 0.2 - (r.y * 0.08 if not locked else 0.0)
	var lw := maxf(1.5, r.x * 0.08)
	var lx := cx - sw * 0.5
	var rx := cx + sw * 0.5
	_lock.draw_line(Vector2(lx, top), Vector2(rx, top), col, lw)
	_lock.draw_line(Vector2(lx, top), Vector2(lx, body.position.y if locked else top + r.y * 0.12), col, lw)
	_lock.draw_line(Vector2(rx, top), Vector2(rx, body.position.y), col, lw)

func _on_piece_changed(id: int) -> void:
	if ext_kind == "fire" and ext_id != null and int(ext_id) == id and Net.building != null:
		if Net.building.pieces.has(id) and not HazoStorage.may_open(Net.building.pieces[id],
				HazoWorldSave.player_name(multiplayer.get_unique_id())):
			close_body()
			return
		_lock.queue_redraw()
		if Net.building.pieces.has(id):
			external_updated("fire", id, Net.building.pieces[id].get("slots", []))
		else:
			close_body()

func close_body() -> void:
	if ext_kind.is_empty():
		return
	ext_kind = ""
	ext_id = null
	body_id = -1
	Net.loot_close()
	var inv := inventory()
	if inv != null:
		inv.external = []
		inv.external_rule = Callable()
	if _open_c == HazoInventory.EXTERNAL:
		_show_container(-1)

func _on_take_all() -> void:
	if _open_c >= 0:
		Net.take_all(_open_c)

func _on_sheet_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_RIGHT:
		return
	if _sack_from_hand:
		_set_open(false)
	elif not _sack_at.is_empty():
		_set_sack([])

func hover_slot(s: HazoSlot, on: bool) -> void:
	if on:
		_hover = s
	elif _hover == s:
		_hover = null

func _process(delta: float) -> void:
	_watch_book()
	if player == null or not is_instance_valid(player):
		return
	if Net.building != null and not Net.building.station_opened.is_connected(open_station):
		Net.building.station_opened.connect(open_station)
		Net.building.fire_opened.connect(open_fire)
		Net.building.piece_changed.connect(_on_piece_changed)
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
	var busy := _craft.busy()
	if busy != _was_busy:
		_was_busy = busy
		_apply_busy()
	for t in _toasts:
		t["age"] = float(t["age"]) + delta
	_toasts = _toasts.filter(func(t): return float(t["age"]) < TOAST_LIFE)
	_overlay.queue_redraw()

func _apply_busy() -> void:
	var show := open and not _was_busy
	_info.visible = show and mode != "craft"
	_panel.visible = show and mode != "craft"
	_char.visible = show and mode == "inv"
	for s in _gear_slots:
		s.visible = show and mode == "inv"
	if _craft != null:
		_craft.visible = open and mode != "inv"
	for s in _hot_slots:
		s.visible = not open or show

func _on_close() -> void:
	if _craft.busy():
		Net.craft_cancel()
	else:
		_set_open(false)

func _draw_overlay() -> void:
	var vs := _overlay.size
	if vs.y < 100.0:
		return
	var u := vs.y / 1080.0
	var font := _overlay.get_theme_default_font()
	_draw_dot(vs, u)
	_draw_prompt(vs, u, font)
	_draw_toasts(vs, u, font)
	_draw_hover(u, font)

func _draw_hover(u: float, font: Font) -> void:
	if not open or _hover == null or not is_instance_valid(_hover) or not _hover.is_visible_in_tree():
		return
	var s := _hover.slot()
	if s.is_empty():
		return
	var text := slot_title(s)
	var fs := int(roundf(16.0 * u))
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := _overlay.get_local_mouse_position() + Vector2(roundf(16.0 * u), roundf(20.0 * u))
	var box := Rect2(at, Vector2(tw + roundf(14.0 * u), fs + roundf(10.0 * u)))
	if box.end.x > _overlay.size.x:
		box.position.x -= box.size.x + roundf(24.0 * u)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.85)
	sb.border_color = Color(1, 1, 1, 0.25)
	sb.set_border_width_all(1)
	_overlay.draw_style_box(sb, box)
	_overlay.draw_string(font, box.position + Vector2(roundf(7.0 * u), roundf(5.0 * u) + fs * 0.8), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

func _draw_dot(vs: Vector2, u: float) -> void:
	if open or player == null or not is_instance_valid(player) or player.is_dead():
		return
	var c := (vs * 0.5).round()
	_overlay.draw_circle(c, maxf(2.0, 3.2 * u), Color(0, 0, 0, 0.45))
	_overlay.draw_circle(c, maxf(1.2, 2.0 * u), Color(1, 1, 1, 0.9))

func _draw_prompt(vs: Vector2, u: float, font: Font) -> void:
	if open or Net.items == null:
		return
	if Net.items.target.is_empty() and Net.bodies != null and Net.bodies.target >= 0:
		_draw_key(vs, u, font, Net.bodies.target_name())
		return
	if Net.items.target.is_empty() and Net.loot != null and not Net.loot.target.is_empty():
		_draw_key(vs, u, font, Net.loot.target_name())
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
	y = maxf(y, Chat.bottom(vs))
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
	UiSounds.play("pickup")
	for t in _toasts:
		if t["id"] == id and float(t["age"]) < TOAST_LIFE * 0.6:
			t["n"] = int(t["n"]) + n
			t["age"] = minf(float(t["age"]), 0.15)
			return
	_toasts.append({"id": id, "n": n, "age": 0.0})

func _input(event: InputEvent) -> void:
	var f := get_viewport().gui_get_focus_owner()
	if UiKit.typing(self) and not (f != null and is_ancestor_of(f)) or player == null or not is_instance_valid(player) or player.is_dead():
		return
	if event.is_action_pressed(&"inventory") or event.is_action_pressed(&"crafting"):
		var want := "inv" if event.is_action_pressed(&"inventory") else "craft"
		if open and mode == want:
			_set_open(false)
		elif not _craft.busy() or not open:
			if open:
				close_body()
				if not _sack_at.is_empty():
					_set_sack([])
			_craft.station_id = -1
			set_mode(want)
			_set_open(true)
		_last_vs = Vector2.ZERO
		get_viewport().set_input_as_handled()
	elif open and _open_c >= 0 and not _craft.busy() and event is InputEventKey \
			and event.pressed and not event.echo and event.is_action(&"block"):
		_on_take_all()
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
	set_mode("station")
	_craft.station_id = id
	open_fire(id)
	_last_vs = Vector2.ZERO
	_set_open(true)
	_craft.refresh()

func set_mode(m: String) -> void:
	mode = m
	_last_vs = Vector2.ZERO
	_apply_busy()

func close() -> void:
	_set_open(false)

func relayout() -> void:
	_last_vs = Vector2.ZERO

func _set_open(v: bool) -> void:
	if open == v:
		return
	open = v
	UiSounds.play("open" if v else "close")
	if not v and _menu != null:
		_menu.hide()
	if not v:
		_craft.station_id = -1
		mode = "inv"
		_hover = null
		_sack_from_hand = false
		if not _sack_at.is_empty():
			_set_sack([])
		close_body()
	_backdrop.visible = v
	_sheet.visible = v
	_close.visible = v
	_craft.visible = v and mode != "inv"
	if v:
		_craft.refresh()
	for s in _hot_slots + _bag_slots + _gear_slots:
		s.mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
	_apply_busy()
	_last_vs = Vector2.ZERO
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
	var order: Array = [HazoInventory.Place.BAG if c != HazoInventory.Place.BAG \
			else HazoInventory.Place.HOTBAR]
	if c == HazoInventory.EXTERNAL:
		order = [HazoInventory.Place.HOTBAR, HazoInventory.Place.BAG] \
				if HazoItems.prefers_hotbar(s["id"]) \
				else [HazoInventory.Place.BAG, HazoInventory.Place.HOTBAR]
	elif _puts_external() and c <= HazoInventory.Place.GEAR:
		order = [HazoInventory.EXTERNAL]
	for to_c in order:
		var j := _stack_with_room(inv.slots(to_c), s)
		if j >= 0:
			Net.inventory_move(c, i, to_c, j, 0)
			return
	for to_c in order:
		var j := inv.slots(to_c).find({})
		if j >= 0:
			Net.inventory_move(c, i, to_c, j, 0)
			return

func slot_menu(c: int, i: int) -> void:
	var inv := inventory()
	if inv == null or i >= inv.slots(c).size() or inv.slots(c)[i].is_empty():
		return
	var s: Dictionary = inv.slots(c)[i]
	var id: StringName = s["id"]
	var n := int(s["n"])
	if _menu == null:
		_menu = PopupMenu.new()
		_menu.id_pressed.connect(func(k: int): if k < _menu_acts.size(): _menu_acts[k].call())
		add_child(_menu)
	_menu.clear()
	_menu_acts.clear()
	_menu.add_separator(HazoItems.display_name(id) + ("  ×%s" % HazoItems.count_text(n) if n > 1 else ""))
	var add := func(label: String, act: Callable):
		_menu.add_item(label, _menu_acts.size())
		_menu_acts.append(act)
	var use := use_label(c, s)
	if use != "":
		add.call(use, use_slot.bind(c, i))
	if HazoItems.holds(id) > 0:
		add.call("Close" if is_open_sack(c, i) else "Open", toggle_sack.bind(c, i))
	if n > 1 and inv.slots(c).has({}):
		add.call("Split", func():
			var to := inventory().slots(c).find({})
			if to >= 0:
				Net.inventory_move(c, i, c, to, n / 2))
	var move := move_label(c)
	if move != "":
		add.call(move, quick_move.bind(c, i))
	if n > 1:
		add.call("Drop one", Net.inventory_drop.bind(c, i, 1))
	add.call("Drop all" if n > 1 else "Drop", Net.inventory_drop.bind(c, i, 0))
	_menu.reset_size()
	_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))

func use_label(c: int, s: Dictionary) -> String:
	var id: StringName = s["id"]
	var act := str(HazoItems.action(id, true).get("act", ""))
	if act in ["eat", "drink"] and c in [HazoInventory.Place.HOTBAR, HazoInventory.Place.BAG]:
		return act.capitalize()
	if HazoItems.wear(id) != "" and c != HazoInventory.Place.GEAR:
		return "Wear"
	if act != "" and c != HazoInventory.Place.GEAR:
		return "Use"
	return ""

func _puts_external() -> bool:
	return ext_kind == "body" or ext_kind == "fire"

func move_label(c: int) -> String:
	if c == HazoInventory.EXTERNAL:
		return "Take"
	if _puts_external() and c <= HazoInventory.Place.GEAR:
		return "Move to body" if ext_kind == "body" else "Move to " + _ext_title.to_lower()
	if c == HazoInventory.Place.GEAR:
		return "Take off"
	return "Move to bag" if c != HazoInventory.Place.BAG else "Move to hotbar"

func use_slot(c: int, i: int) -> void:
	var inv := inventory()
	if inv == null or i >= inv.slots(c).size() or inv.slots(c)[i].is_empty():
		return
	var s: Dictionary = inv.slots(c)[i]
	var act := str(HazoItems.action(s["id"], true).get("act", ""))
	if act in ["eat", "drink"] and c in [HazoInventory.Place.HOTBAR, HazoInventory.Place.BAG]:
		Net.use_slot(c, i)
		return
	if HazoItems.wear(s["id"]) != "" and c != HazoInventory.Place.GEAR:
		var gear := inv.slots(HazoInventory.Place.GEAR)
		var to := -1
		for j in gear.size():
			if inv.accepts(HazoInventory.Place.GEAR, j, s):
				to = j
				if gear[j].is_empty():
					break
		if to >= 0:
			Net.inventory_move(c, i, HazoInventory.Place.GEAR, to, 0)
		return
	if inv.hotbar.is_empty():
		return
	if c == HazoInventory.Place.HOTBAR:
		selected = i
	else:
		Net.inventory_move(c, i, HazoInventory.Place.HOTBAR, selected, 0)
	Net.select_slot(selected)
	_set_open(false)

static func _stack_with_room(to: Array, s: Dictionary) -> int:
	if s.has("c"):
		return -1
	for j in to.size():
		if not to[j].is_empty() and to[j]["id"] == s["id"] \
				and int(to[j]["n"]) < HazoItems.max_stack(s["id"]):
			return j
	return -1

func _can_drop_ground(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("hazo_slot")

func _drop_ground(_at: Vector2, data: Variant) -> void:
	Net.inventory_drop(int(data["c"]), int(data["i"]), 0)
