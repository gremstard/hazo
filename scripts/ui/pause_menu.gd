class_name PauseMenu
extends CanvasLayer

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

var _box: VBoxContainer
var _panel: PanelContainer
var _settings: SettingsPanel
var _dim: ColorRect
var _open := false

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	_panel.custom_minimum_size = Vector2(720, 520)
	centre.add_child(_panel)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_panel.add_child(_box)

	_dim = dim
	_show_root()
	_set_open(false)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_set_open(not _open)
		get_viewport().set_input_as_handled()

func _set_open(open: bool) -> void:
	_open = open
	visible = open
	_dim.visible = open
	get_tree().paused = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		_show_root()

func _clear() -> void:
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)

func _save() -> void:
	if HazoWorld.current != null:
		HazoWorld.current.save_now()

func _show_root() -> void:
	_clear()
	_box.add_child(UiKit.title("Paused", 34))
	_box.add_child(UiKit.spacer(10))
	_box.add_child(UiKit.button("Resume", func(): _set_open(false)))
	_box.add_child(UiKit.button("Settings", _show_settings))
	var saves := multiplayer.multiplayer_peer != null and multiplayer.is_server() \
			and HazoWorldFile.current != null
	_box.add_child(UiKit.button("Save to Main Menu" if saves else "Leave to Main Menu", func():
		get_tree().paused = false
		_save()
		get_tree().change_scene_to_file(MAIN_MENU)))
	_box.add_child(UiKit.button("Save and Quit" if saves else "Quit", func():
		_save()
		get_tree().quit()))

func _show_settings() -> void:
	_clear()
	_box.add_child(UiKit.title("Settings", 30))
	_settings = SettingsPanel.new()
	_settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings.closed.connect(_show_root)
	_box.add_child(_settings)
