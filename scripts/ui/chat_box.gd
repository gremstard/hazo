extends CanvasLayer

const FADE_AFTER := 7.0
const MAX_LINES := 60

var typing: bool = false
var active: bool = false:
	set(v):
		active = v
		if not v:
			_close()
		visible = v

var _log: RichTextLabel
var _entry: LineEdit
var _root: MarginContainer
var _area := false
var _last_vs := Vector2.ZERO
const SHOW_LINES := 8
const AREA_TINT := Color(1.0, 0.92, 0.6)
var _roster: PanelContainer
var _roster_text: RichTextLabel
var _quiet: float = 0.0

func _ready() -> void:
	visible = false
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := MarginContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.fit_content = false
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_active = false
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.add_theme_color_override("default_color", Color(1, 1, 1, 0.92))
	_log.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_log.add_theme_constant_override("shadow_offset_x", 1)
	_log.add_theme_constant_override("shadow_offset_y", 1)
	col.add_child(_log)

	_entry = LineEdit.new()
	_entry.max_length = 200
	_entry.visible = false
	_entry.add_theme_stylebox_override("normal", UiKit.box(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 0, 6, 3))
	_entry.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 0, 6, 3))
	_entry.text_submitted.connect(_on_submit)
	col.add_child(_entry)

	_build_roster()

	Net.chat_line.connect(_append)
	Net.roster_changed.connect(_refresh_roster)
	_refresh_roster()

func _build_roster() -> void:
	_roster = PanelContainer.new()
	_roster.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_roster.offset_top = 60
	_roster.offset_left = -170
	_roster.offset_right = 170
	_roster.visible = false
	_roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster.add_theme_stylebox_override("panel", UiKit.panel_style(Color(0, 0, 0, 0.55)))
	add_child(_roster)

	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	_roster.add_child(m)

	_roster_text = RichTextLabel.new()
	_roster_text.bbcode_enabled = true
	_roster_text.fit_content = true
	_roster_text.custom_minimum_size = Vector2(300, 0)
	_roster_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(_roster_text)

func _layout(vs: Vector2) -> void:
	var u := vs.y / 1080.0
	var fs := UiKit.px(int(roundf(13.0 * u)))
	var w := roundf(420.0 * u)
	var right := HazoInventoryHud.column_left(vs) - roundf(12.0 * u)
	var top := roundf(42.0 * u)
	_root.position = Vector2(right - w, top)
	_root.size = Vector2(w, 0)
	_log.custom_minimum_size = Vector2(w, roundf(fs * 1.45) * SHOW_LINES)
	_log.add_theme_font_size_override("normal_font_size", fs)
	_entry.add_theme_font_size_override("font_size", fs)
	_entry.custom_minimum_size = Vector2(w, 0)

func bottom(vs: Vector2) -> float:
	if not active or _root == null or (_log.modulate.a < 0.05 and not typing) \
			or (_log.get_parsed_text().strip_edges().is_empty() and not typing):
		return 0.0
	return _root.position.y + _log.custom_minimum_size.y + (vs.y / 1080.0) * 34.0

func _append(line: String) -> void:
	_log.append_text("[right]" + line.replace("[", "[lb]") + "[/right]\n")
	while _log.get_line_count() > MAX_LINES:
		_log.remove_paragraph(0)
	_quiet = 0.0
	_log.modulate.a = 1.0

func _refresh_roster() -> void:
	var ids: Array = Net.roster.keys()
	ids.sort()
	var lines := ["[b]Players (%d)[/b]" % ids.size()]
	for id in ids:
		var tag := " [color=#9fd]you[/color]" if id == multiplayer.get_unique_id() else ""
		var hosting := " [color=#fd9]host[/color]" if id == 1 else ""
		lines.append("%s%s%s" % [Net.roster[id], hosting, tag])
	_roster_text.text = "\n".join(lines)

func _process(delta: float) -> void:
	if not active:
		return
	var vs := get_viewport().get_visible_rect().size
	if vs != _last_vs:
		_last_vs = vs
		_layout(vs)
	if _roster != null:
		_roster.visible = Input.is_action_pressed(&"show_roster")
	if typing:
		return
	_quiet += delta
	if _quiet > FADE_AFTER:
		_log.modulate.a = maxf(0.0, _log.modulate.a - delta * 0.8)

func _unhandled_input(event: InputEvent) -> void:
	if typing or not active:
		return
	if event.is_action_pressed(&"chat_open") or event.is_action_pressed(&"chat_send"):
		_open(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"chat_area"):
		_open(true)
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not typing:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()

func _open(area: bool) -> void:
	_area = area
	_entry.placeholder_text = "Say aloud, to those near..." if area else "Say to everyone..."
	_entry.add_theme_color_override("font_color", AREA_TINT if area else Color.WHITE)
	typing = true
	_quiet = 0.0
	_log.modulate.a = 1.0
	_entry.visible = true
	_entry.text = ""
	_entry.grab_focus()

func _close() -> void:
	typing = false
	_entry.visible = false
	_entry.release_focus()

func _on_submit(text: String) -> void:
	if _area:
		Net.send_area(text)
	else:
		Net.send_chat(text)
	_close()
