class_name HazoSlot
extends Control

var hud: HazoInventoryHud
var container := 0
var index := 0
var selected := false
var hint := ""
var ghost: StringName = &""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(func(): hud.hover_slot(self, true))
	mouse_exited.connect(func(): hud.hover_slot(self, false))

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
	sb.bg_color = Color(0, 0, 0, 0.45)
	sb.set_corner_radius_all(int(size.x * 0.04))
	sb.set_border_width_all(maxi(2, int(size.x * 0.06)))
	sb.border_color = Color(1, 1, 1, 0.9) if selected else Color(1, 1, 1, 0.16)
	draw_style_box(sb, r)
	var s := slot()
	var font := get_theme_default_font()
	if s.is_empty():
		if ghost != &"":
			var gt: Texture2D = hud.icons.icon(ghost)
			if gt != null:
				var m := size.x * 0.16
				draw_texture_rect(gt, Rect2(Vector2(m, m), size - Vector2(m, m) * 2.0), false,
						Color(0, 0, 0, 0.55))
			return
		if hint != "":
			var hs := int(size.y * 0.2)
			while hs > 6 and font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x \
					> size.x * 0.9:
				hs -= 1
			draw_string(font, Vector2(0, size.y * 0.5 + hs * 0.36), hint, HORIZONTAL_ALIGNMENT_CENTER,
					size.x, hs, Color(1, 1, 1, 0.28))
		return
	if hud.is_open_sack(container, index):
		var lit := StyleBoxFlat.new()
		lit.bg_color = Color(1, 1, 1, 0.1)
		lit.set_corner_radius_all(int(size.x * 0.04))
		draw_style_box(lit, r)
	var tex := hud.icons.icon(s["id"])
	var inset := r.grow(-size.x * 0.14)
	var tint := Color(1, 1, 1)
	if s["id"] == &"ingot" and HazoAlloys.is_key(str(s.get("m", ""))):
		tint = HazoAlloys.color(str(s["m"]), Net.alloys.seed).lightened(0.15)
	if tex != null:
		draw_texture_rect(tex, inset, false, tint)
	else:
		var initial := HazoItems.display_name(s["id"]).left(1)
		draw_string(font, Vector2(0, size.y * 0.62), initial, HORIZONTAL_ALIGNMENT_CENTER,
				size.x, int(size.y * 0.4), Color(1, 1, 1, 0.8))
	var cells := int(HazoItems.def(s["id"]).get("cells", 0))
	if cells > 0:
		var full := float(cells * HazoScrap.CELL)
		var k := clampf(float(HazoUse.charge_of(s)) / full, 0.0, 1.0)
		var bar := Rect2(size.x * 0.12, size.y * 0.84, size.x * 0.76, maxf(2.0, size.y * 0.05))
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)),
				Color(0.95, 0.74, 0.14) if k > 0.15 else Color(0.9, 0.3, 0.2))
	if HazoWear.wears(s["id"]) and HazoWear.left(s) < HazoWear.max_of(s["id"]):
		var w := clampf(HazoWear.left(s) / HazoWear.max_of(s["id"]), 0.0, 1.0)
		var wb := Rect2(size.x * 0.12, size.y * (0.76 if cells > 0 else 0.84), size.x * 0.76,
				maxf(2.0, size.y * 0.05))
		draw_rect(wb, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(wb.position, Vector2(wb.size.x * w, wb.size.y)),
				Color(0.92, 0.92, 0.9).lerp(Color(0.9, 0.3, 0.2), 1.0 - w))
	if s["id"] == &"molten_lead":
		var hk := clampf(float(s.get("h", HazoGuns.MOLTEN_SECONDS)) / HazoGuns.MOLTEN_SECONDS, 0.0, 1.0)
		var hb := Rect2(size.x * 0.12, size.y * 0.76, size.x * 0.76, maxf(2.0, size.y * 0.05))
		draw_rect(hb, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(hb.position, Vector2(hb.size.x * hk, hb.size.y)), Color(1.0, 0.55, 0.18))
	var mag := HazoGuns.is_mag(s["id"])
	if mag or (HazoGuns.is_gun(s["id"]) and HazoGuns.capacity(s) > 0):
		var gfs := int(size.y * 0.24)
		var gat := Vector2(0, size.y - size.y * 0.08)
		var rounds := str(HazoGuns.loaded(s))
		var live := HazoGuns.loaded(s) > 0 if mag else HazoGuns.ready_to_fire(s)
		var col := Color(1.0, 0.93, 0.6) if live else Color(0.95, 0.35, 0.25)
		draw_string_outline(font, gat, rounds, HORIZONTAL_ALIGNMENT_RIGHT, size.x - size.x * 0.1,
				gfs, 4, Color(0, 0, 0, 0.8))
		draw_string(font, gat, rounds, HORIZONTAL_ALIGNMENT_RIGHT, size.x - size.x * 0.1, gfs, col)
	if int(s["n"]) > 1:
		var fs := int(size.y * 0.24)
		var text := HazoItems.count_text(int(s["n"]))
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
	if not (data is Dictionary and data.has("hazo_slot")):
		return false
	var inv := hud.inventory()
	if inv == null:
		return false
	var from := inv.slots(int(data["c"]))
	var i := int(data["i"])
	return i < from.size() and inv.accepts(container, index, from[i])

func _drop_data(_at: Vector2, data: Variant) -> void:
	Net.inventory_move(int(data["c"]), int(data["i"]), container, index, 0)

func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not hud.open:
		return
	var s := slot()
	if s.is_empty():
		return
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.shift_pressed:
			hud.show_info(container, index)
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		hud.slot_menu(container, index)
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed:
		hud.quick_move(container, index)
		accept_event()
