class_name HazoSlot
extends Control

var hud: HazoInventoryHud
var container := 0
var index := 0
var key_label := ""
var selected := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func slot() -> Dictionary:
	var inv := hud.inventory()
	if inv == null:
		return {}
	var a := inv.slots(container)
	return a[index] if index < a.size() else {}

func _draw() -> void:
	if size.y < 8.0:
		return
	var r := Rect2(Vector2.ZERO, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.42)
	sb.set_corner_radius_all(int(size.x * 0.12))
	sb.set_border_width_all(maxi(1, int(size.x * 0.03)))
	sb.border_color = Color(1, 1, 1, 0.85) if selected else Color(1, 1, 1, 0.10)
	draw_style_box(sb, r)
	var s := slot()
	var font := get_theme_default_font()
	if not key_label.is_empty():
		draw_string(font, Vector2(size.x * 0.08, size.y * 0.24), key_label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, int(size.y * 0.2), Color(1, 1, 1, 0.45))
	if s.is_empty():
		return
	var tex := hud.icons.icon(s["id"])
	var inset := r.grow(-size.x * 0.12)
	if tex != null:
		draw_texture_rect(tex, inset, false)
	else:
		var initial := HazoItems.display_name(s["id"]).left(1)
		draw_string(font, Vector2(0, size.y * 0.62), initial, HORIZONTAL_ALIGNMENT_CENTER,
				size.x, int(size.y * 0.4), Color(1, 1, 1, 0.8))
	if int(s["n"]) > 1:
		var fs := int(size.y * 0.24)
		var text := str(s["n"])
		var at := Vector2(0, size.y - size.y * 0.08)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, size.x - size.x * 0.1,
				fs, 4, Color(0, 0, 0, 0.8))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, size.x - size.x * 0.1, fs,
				Color(1, 1, 1))

func _get_drag_data(_at: Vector2) -> Variant:
	var s := slot()
	if s.is_empty() or not hud.open:
		return null
	var preview := TextureRect.new()
	preview.texture = hud.icons.icon(s["id"])
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = size * 0.9
	preview.modulate = Color(1, 1, 1, 0.85)
	set_drag_preview(preview)
	return {"hazo_slot": true, "c": container, "i": index}

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("hazo_slot")

func _drop_data(_at: Vector2, data: Variant) -> void:
	Net.inventory_move(int(data["c"]), int(data["i"]), container, index, 0)

func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or not hud.open:
		return
	var s := slot()
	if s.is_empty():
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT and int(s["n"]) > 1:
		var to := hud.inventory().slots(container).find({})
		if to >= 0:
			Net.inventory_move(container, index, container, to, int(s["n"]) / 2)
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed:
		hud.quick_move(container, index)
		accept_event()
