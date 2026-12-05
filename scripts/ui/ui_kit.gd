class_name UiKit
extends RefCounted

const BG := Color(0.07, 0.08, 0.10, 0.96)
const PANEL := Color(0.11, 0.12, 0.15, 0.97)
const TEXT := Color(0.88, 0.90, 0.93)
const DIM := Color(0.58, 0.62, 0.68)
const ACCENT := Color(0.47, 0.72, 0.42)

static func panel_style(color: Color = PANEL, radius: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	return s

static func title(text: String, size: int = 40) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT)
	return l

static func caption(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, on_press: Callable, min_width: int = 240) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 42)
	b.add_theme_font_size_override("font_size", 17)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b

static func row(label_text: String, control: Control, hint: String = "") -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(190, 0)
	l.add_theme_color_override("font_color", TEXT)
	line.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(control)
	box.add_child(line)
	if hint != "":
		var h := caption(hint)
		h.custom_minimum_size = Vector2(0, 0)
		box.add_child(h)
	return box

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
	readout.custom_minimum_size = Vector2(84, 0)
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
