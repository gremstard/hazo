class_name HazoKeysPanel
extends VBoxContainer

var _buttons := {}
var _waiting := &""

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	add_child(UiKit.title("KEYS", 18))
	for a in HazoKeys.ACTIONS:
		var b := UiKit.button("", _listen.bind(a[0]), 160)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.custom_minimum_size.y = 32
		_buttons[a[0]] = b
		add_child(UiKit.row(a[1], b))
	for f in HazoKeys.FIXED:
		var l := UiKit.title(f[1], 15)
		l.add_theme_color_override("font_color", UiKit.WHITE)
		add_child(UiKit.row(f[0], l))
	add_child(UiKit.button("Reset keys", func():
		HazoKeys.reset()
		_waiting = &""
		_show(), 220))
	_show()

func _show() -> void:
	for a in _buttons:
		(_buttons[a] as Button).text = "..." if a == _waiting else HazoKeys.name_of(HazoKeys.current(a))

func _listen(action: StringName) -> void:
	_waiting = action
	_show()

func _input(event: InputEvent) -> void:
	if _waiting == &"" or not is_visible_in_tree():
		return
	var picked: InputEvent = null
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			_waiting = &""
			_show()
			get_viewport().set_input_as_handled()
			return
		var k := InputEventKey.new()
		k.physical_keycode = (event as InputEventKey).physical_keycode
		picked = k
	elif event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT,
				MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		var m := InputEventMouseButton.new()
		m.button_index = (event as InputEventMouseButton).button_index
		picked = m
	if picked == null:
		return
	get_viewport().set_input_as_handled()
	HazoKeys.bind(_waiting, picked)
	_waiting = &""
	_show()
