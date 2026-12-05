class_name HazoCraftPanel
extends Panel

const ROW := 66.0
const WIDTH := 440.0

var hud: HazoInventoryHud
var _scroll: ScrollContainer
var _list: VBoxContainer
var _rows: Array[HazoRecipeRow] = []
var _station := false
var _check_t := 0.0

func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, 0.92)
	sb.set_corner_radius_all(3)
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	for r in HazoCrafting.RECIPES:
		var row := HazoRecipeRow.new()
		row.panel = self
		row.recipe = r
		_list.add_child(row)
		_rows.append(row)
	if hud != null and hud.icons != null:
		hud.icons.ready_icon.connect(func(_id): refresh())

func layout(u: float, bag: Rect2) -> void:
	var pad := roundf(10.0 * u)
	var w := roundf(WIDTH * u)
	var h := maxf(bag.size.y, roundf(560.0 * u))
	size = Vector2(w, h)
	position = Vector2(bag.position.x - w - roundf(14.0 * u), bag.position.y + bag.size.y - h)
	position.y = maxf(position.y, roundf(110.0 * u))
	_scroll.position = Vector2(pad, pad)
	_scroll.size = size - Vector2(pad, pad) * 2.0
	_list.add_theme_constant_override("separation", roundf(4.0 * u))
	for row in _rows:
		row.custom_minimum_size = Vector2(0, roundf(ROW * u))
	refresh()

func at_station() -> bool:
	return _station

func refresh() -> void:
	for row in _rows:
		row.queue_redraw()

func _process(delta: float) -> void:
	if not visible:
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.4
	var p := hud.player
	var now := p != null and is_instance_valid(p) and Net.building != null \
			and Net.building.near_station(p.global_position)
	if now != _station:
		_station = now
		refresh()

class HazoRecipeRow extends Control:
	var panel: HazoCraftPanel
	var recipe: Dictionary
	var _hover := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(_set_hover.bind(true))
		mouse_exited.connect(_set_hover.bind(false))

	func _set_hover(on: bool) -> void:
		_hover = on
		queue_redraw()

	func _draw() -> void:
		if size.y < 8.0 or panel == null or panel.hud == null:
			return
		var inv := panel.hud.inventory()
		if inv == null:
			return
		var u := size.y / HazoCraftPanel.ROW
		var miss := HazoCrafting.missing(inv, recipe, panel.at_station())
		var ok := miss.is_empty()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.10 if _hover and ok else (0.05 if ok else 0.02))
		sb.set_corner_radius_all(int(3.0 * u))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var font := get_theme_default_font()
		var a := 1.0 if ok else 0.45
		var icon_s := size.y - 8.0 * u
		var tex := panel.hud.icons.icon(recipe["out"])
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2(4.0 * u, 4.0 * u), Vector2(icon_s, icon_s)), false,
					Color(1, 1, 1, a))
		var x := icon_s + 14.0 * u
		var title := HazoItems.display_name(recipe["out"])
		if int(recipe["n"]) > 1:
			title += "  ×%d" % int(recipe["n"])
		var fs := int(19.0 * u)
		draw_string(font, Vector2(x, 25.0 * u), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(1, 1, 1, a))
		var short: Dictionary = miss.get("items", {})
		var parts := []
		for id in recipe["in"]:
			parts.append([str(int(recipe["in"][id])) + " " + HazoItems.display_name(id), short.has(id)])
		var tools_missing: Array = miss.get("tools", [])
		for t in recipe.get("tools", []):
			parts.append(["(" + HazoItems.display_name(t) + ")", tools_missing.has(t)])
		if recipe.get("station", false):
			parts.append(["(Workstation)", miss.has("station")])
		var sx := x
		var sfs := int(15.0 * u)
		for i in parts.size():
			var text: String = parts[i][0] + ("   " if i < parts.size() - 1 else "")
			var c := Color(1.0, 0.45, 0.4, 0.9) if parts[i][1] else Color(0.8, 0.82, 0.85, 0.85 * a + 0.1)
			draw_string(font, Vector2(sx, 50.0 * u), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, c)
			sx += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		Net.craft(str(recipe["id"]), 5 if mb.shift_pressed else 1)
		accept_event()
