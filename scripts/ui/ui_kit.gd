class_name UiKit
extends RefCounted

const BG := Color(0.0, 0.0, 0.0, 0.97)
const PANEL := Color(0.0, 0.0, 0.0, 0.92)
const TEXT := Color(1.0, 0.84, 0.10)
const DIM := Color(0.66, 0.55, 0.12)
const WHITE := Color(0.94, 0.94, 0.94)
const WHITE_DIM := Color(0.42, 0.42, 0.42)
const ACCENT := Color(0.22, 1.0, 0.08)

const NEON_RED := Color(1.0, 0.06, 0.18)
const NEON_ORANGE := Color(1.0, 0.62, 0.0)
const NEON_GREEN := Color(0.22, 1.0, 0.08)
const NEON_BLUE := Color(0.16, 0.32, 1.0)

const BODY_FONT := "res://assets/NotJamFontPack/NotJamMonoClean13/Not Jam Mono Clean 13.ttf"
const TITLE_FONT := "res://assets/NotJamFontPack/NotJamGiantUI22/Not Jam Giant UI 22.ttf"
const MONO := ["Menlo", "SF Mono", "Consolas", "Cascadia Mono", "DejaVu Sans Mono",
		"Liberation Mono", "Noto Sans Mono", "Ubuntu Mono", "monospace"]

static var _font: Font
static var _title_font: Font
static var _theme: Theme

static func typing(n: Node) -> bool:
	if Chat.typing:
		return true
	var f := n.get_viewport().gui_get_focus_owner() if n.is_inside_tree() else null
	return f is LineEdit or f is TextEdit or f is SpinBox

static func font() -> Font:
	if _font == null:
		_font = _pixel(BODY_FONT)
	return _font

static func title_font() -> Font:
	if _title_font == null:
		_title_font = _pixel(TITLE_FONT)
	return _title_font

static func _pixel(path: String) -> Font:
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(MONO)
	fallback.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var f := load(path) as FontFile
	if f == null:
		return fallback
	f = f.duplicate() as FontFile
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	f.fallbacks = [fallback]
	return f

static func box(bg: Color, border: Color = Color.TRANSPARENT, width: int = 0,
		margin_x: int = 14, margin_y: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.content_margin_left = margin_x
	s.content_margin_right = margin_x
	s.content_margin_top = margin_y
	s.content_margin_bottom = margin_y
	return s

static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 26

	t.set_color("font_color", "Label", TEXT)

	_style_button(t, "Button", WHITE)
	_style_button(t, "OptionButton", WHITE)
	_style_button(t, "MenuButton", WHITE)
	for type in ["CheckButton", "CheckBox"]:
		t.set_color("font_color", type, WHITE)
		t.set_color("font_hover_color", type, TEXT)
		t.set_color("font_pressed_color", type, WHITE)
		t.set_color("font_focus_color", type, WHITE)
		t.set_color("font_hover_pressed_color", type, TEXT)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			t.set_stylebox(st, type, StyleBoxEmpty.new())

	var field := box(Color.BLACK, WHITE_DIM, 1, 10, 6)
	var field_focus := box(Color.BLACK, WHITE, 1, 10, 6)
	for type in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", type, field)
		t.set_stylebox("focus", type, field_focus)
		t.set_stylebox("read_only", type, field)
		t.set_color("font_color", type, WHITE)
		t.set_color("font_placeholder_color", type, WHITE_DIM)
		t.set_color("caret_color", type, TEXT)
		t.set_color("selection_color", type, Color(TEXT, 0.35))

	var popup := box(Color.BLACK, WHITE, 1, 4, 4)
	t.set_stylebox("panel", "PopupMenu", popup)
	t.set_stylebox("hover", "PopupMenu", box(WHITE, Color.TRANSPARENT, 0, 6, 2))
	t.set_color("font_color", "PopupMenu", WHITE)
	t.set_color("font_hover_color", "PopupMenu", Color.BLACK)

	t.set_stylebox("panel", "PanelContainer", panel_style())
	t.set_stylebox("panel", "TooltipPanel", box(Color.BLACK, TEXT, 1, 8, 4))
	t.set_color("font_color", "TooltipLabel", TEXT)

	var track := box(WHITE_DIM, Color.TRANSPARENT, 0, 0, 1)
	var filled := box(WHITE, Color.TRANSPARENT, 0, 0, 1)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", box(TEXT, Color.TRANSPARENT, 0, 0, 1))

	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(Color(1, 1, 1, 0.06), Color.TRANSPARENT, 0, 3, 3))
		t.set_stylebox("grabber", bar, box(WHITE_DIM, Color.TRANSPARENT, 0, 3, 3))
		t.set_stylebox("grabber_highlight", bar, box(WHITE, Color.TRANSPARENT, 0, 3, 3))
		t.set_stylebox("grabber_pressed", bar, box(TEXT, Color.TRANSPARENT, 0, 3, 3))

	t.set_stylebox("panel", "TabContainer", box(Color.BLACK, WHITE_DIM, 1, 14, 12))
	t.set_stylebox("tab_selected", "TabContainer", box(Color.BLACK, WHITE, 1, 14, 6))
	t.set_stylebox("tab_unselected", "TabContainer", box(Color.BLACK, Color.TRANSPARENT, 0, 14, 6))
	t.set_stylebox("tab_hovered", "TabContainer", box(Color.BLACK, WHITE_DIM, 1, 14, 6))
	t.set_color("font_selected_color", "TabContainer", WHITE)
	t.set_color("font_unselected_color", "TabContainer", WHITE_DIM)
	t.set_color("font_hovered_color", "TabContainer", WHITE)
	_theme = t
	return t

static func _style_button(t: Theme, type: String, c: Color) -> void:
	for st in _button_styles(c):
		t.set_stylebox(st, type, _button_styles(c)[st])
	for k in _button_colors(c):
		t.set_color(k, type, _button_colors(c)[k])

static func _button_styles(c: Color, glow: int = 0) -> Dictionary:
	var normal := box(Color(0, 0, 0, 0.85), c, 2, 16, 8)
	var hover := box(c, c, 2, 16, 8)
	var pressed := box(c.darkened(0.25), c.darkened(0.25), 2, 16, 8)
	var disabled := box(Color(0, 0, 0, 0.85), Color(c, 0.25), 2, 16, 8)
	var focus := box(Color.TRANSPARENT, Color(c, 0.7), 1, 16, 8)
	focus.expand_margin_left = -4
	focus.expand_margin_right = -4
	focus.expand_margin_top = -4
	focus.expand_margin_bottom = -4
	if glow > 0:
		for s in [normal, hover]:
			s.shadow_color = Color(c, 0.45)
			s.shadow_size = glow
	return {"normal": normal, "hover": hover, "pressed": pressed,
			"hover_pressed": pressed, "disabled": disabled, "focus": focus}

static func _button_colors(c: Color) -> Dictionary:
	return {"font_color": c, "font_hover_color": Color.BLACK,
			"font_pressed_color": Color.BLACK, "font_hover_pressed_color": Color.BLACK,
			"font_focus_color": c, "font_disabled_color": Color(c, 0.3)}

static func color_button(text: String, c: Color, on_press: Callable, font_size: int = 26) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", px(font_size))
	var styles := _button_styles(c, 10)
	for st in styles:
		b.add_theme_stylebox_override(st, styles[st])
	var colors := _button_colors(c)
	for k in colors:
		b.add_theme_color_override(k, colors[k])
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b

static func panel_style(color: Color = PANEL, _radius: int = 0) -> StyleBoxFlat:
	var s := box(color, Color(TEXT, 0.35), 1, 18, 14)
	return s

static func px(size: int) -> int:
	return maxi(13, roundi(size / 13.0) * 13)

static func title(text: String, size: int = 40) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", TEXT)
	return l

static func caption(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, on_press: Callable, min_width: int = 240) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 42)
	b.add_theme_font_size_override("font_size", 26)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b

static func row(label_text: String, control: Control, hint: String = "") -> VBoxContainer:
	var box_ := VBoxContainer.new()
	box_.add_theme_constant_override("separation", 2)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(210, 0)
	l.add_theme_color_override("font_color", TEXT)
	line.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(control)
	box_.add_child(line)
	if hint != "":
		var h := caption(hint)
		h.custom_minimum_size = Vector2(0, 0)
		box_.add_child(h)
	return box_

static func slider(value: float, minimum: float, maximum: float, step: float,
		suffix: String, on_change: Callable) -> HBoxContainer:
	var wrap := HBoxContainer.new()
	wrap.add_theme_constant_override("separation", 10)
	var s := HSlider.new()
	s.min_value = minimum
	s.max_value = maximum
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(220, 24)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var readout := Label.new()
	readout.custom_minimum_size = Vector2(90, 0)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.add_theme_color_override("font_color", DIM)
	var fmt := func(v: float) -> String:
		return ("%d%s" % [int(round(v)), suffix]) if step >= 1.0 else ("%.2f%s" % [v, suffix])
	readout.text = fmt.call(value)
	s.value_changed.connect(func(v: float):
		readout.text = fmt.call(v)
		if on_change.is_valid():
			on_change.call(v))
	wrap.add_child(s)
	wrap.add_child(readout)
	return wrap

static func text_field(value: String, max_len: int, on_change: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.max_length = max_len
	e.custom_minimum_size.x = 240
	e.text_submitted.connect(func(s: String): on_change.call(s))
	e.focus_exited.connect(func(): on_change.call(e.text))
	return e

static func checkbox(value: bool, on_change: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = value
	if on_change.is_valid():
		c.toggled.connect(func(v: bool): on_change.call(v))
	return c

static func dropdown(options: Array, selected: int, on_change: Callable) -> OptionButton:
	var o := OptionButton.new()
	for i in options.size():
		o.add_item(str(options[i]), i)
	o.selected = clampi(selected, 0, maxi(options.size() - 1, 0))
	if on_change.is_valid():
		o.item_selected.connect(func(i: int): on_change.call(i))
	return o

static func scroll(content: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return sc

static func spacer(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c

static func leader(name_: String, value: String, width: int = 40) -> String:
	var dots := maxi(2, width - name_.length() - value.length() - 2)
	return "%s %s %s" % [name_, ".".repeat(dots), value]
