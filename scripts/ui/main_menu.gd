class_name MainMenu
extends Control

const WORLD := "res://levels/world.tscn"

var _seed_field: LineEdit
var _last_address: String = "127.0.0.1"
var _settings_panel: SettingsPanel
var _root_box: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	panel.custom_minimum_size = Vector2(760, 560)
	centre.add_child(panel)

	_root_box = VBoxContainer.new()
	_root_box.add_theme_constant_override("separation", 14)
	panel.add_child(_root_box)

	_show_main()

func _clear() -> void:
	for c in _root_box.get_children():
		c.queue_free()
		_root_box.remove_child(c)

func _show_main() -> void:
	_clear()
	_settings_panel = null

	_root_box.add_child(UiKit.title("HAZO", 52))
	_root_box.add_child(UiKit.spacer(18))

	_seed_field = LineEdit.new()
	_seed_field.text = str(GameSettings.world_seed)
	_seed_field.placeholder_text = "seed"
	_seed_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_field.text_submitted.connect(func(_t): _commit_seed())
	_seed_field.focus_exited.connect(_commit_seed)

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 10)
	seed_row.add_child(_seed_field)
	seed_row.add_child(UiKit.button("Randomise", func():
		_seed_field.text = str(GameSettings.randomise_seed()), 130))
	_root_box.add_child(UiKit.row("Seed", seed_row))

	_root_box.add_child(UiKit.spacer(14))
	_root_box.add_child(UiKit.button("Play", _play_solo))
	_root_box.add_child(UiKit.button("Multiplayer", _show_multiplayer))
	_root_box.add_child(UiKit.button("Settings", _show_settings))
	_root_box.add_child(UiKit.button("Credits", _show_credits))
	_root_box.add_child(UiKit.button("Quit", func(): get_tree().quit()))
	_root_box.add_child(UiKit.spacer(6))
	_root_box.add_child(UiKit.caption(HazoVersion.pretty()))

func _commit_seed() -> void:
	if _seed_field == null:
		return
	var text := _seed_field.text.strip_edges()
	var value: int
	if text.is_valid_int():
		value = absi(text.to_int())
	elif text == "":
		value = GameSettings.world_seed
	else:
		value = absi(hash(text)) % 1000000000
	GameSettings.set_value(&"world", &"world_seed", value)
	_seed_field.text = str(GameSettings.world_seed)

func _show_multiplayer() -> void:
	_clear()
	_root_box.add_child(UiKit.title("Multiplayer", 30))
	_root_box.add_child(UiKit.spacer(8))

	var port_field := LineEdit.new()
	port_field.text = str(Net.DEFAULT_PORT)
	port_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_box.add_child(UiKit.row("Port", port_field))

	var addr_field := LineEdit.new()
	addr_field.text = _last_address
	addr_field.placeholder_text = Net.local_address()
	addr_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_box.add_child(UiKit.row("Address", addr_field))

	var code_field := LineEdit.new()
	code_field.max_length = 6
	code_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_box.add_child(UiKit.row("Code", code_field))

	var msg := UiKit.caption("")
	_root_box.add_child(msg)
	if not Net.status.is_connected(msg.set_text):
		Net.status.connect(msg.set_text)

	_root_box.add_child(UiKit.spacer(10))
	_root_box.add_child(UiKit.button("Host", func():
		_commit_seed()
		if Net.host(int(port_field.text), HazoGameType.Type.LOCAL) == OK:
			if not Net.invite_code.is_empty():
				msg.add_theme_font_size_override("font_size", 28)
				msg.text = Net.invite_code
				await get_tree().create_timer(2.5).timeout
			_enter_world()))
	_root_box.add_child(UiKit.button("Join", func():
		_last_address = addr_field.text.strip_edges()
		if Net.join(_last_address, int(port_field.text), code_field.text) == OK:
			_await_join(msg)))
	_root_box.add_child(UiKit.button("Back", _show_main))

func _await_join(msg: Label) -> void:
	var waited := 0.0
	while waited < 12.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if not multiplayer.has_multiplayer_peer():
			return
		if Net.joined:
			msg.text = "Fetching world settings..."
			Net.request_world_config.rpc_id(1)
			var cfg_wait := 0.0
			while Net.world_config.is_empty() and cfg_wait < 10.0:
				await get_tree().process_frame
				cfg_wait += get_process_delta_time()
			_enter_world()
			return
	msg.text = "Timed out connecting."
	Net.leave()

func _enter_world() -> void:
	get_tree().change_scene_to_file(WORLD)

func _show_settings() -> void:
	_clear()
	_root_box.add_child(UiKit.title("Settings", 32))
	_settings_panel = SettingsPanel.new()
	_settings_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_panel.closed.connect(_show_main)
	_root_box.add_child(_settings_panel)

func _show_credits() -> void:
	_clear()
	_root_box.add_child(UiKit.title("Credits", 32))
	_root_box.add_child(HazoCredits.build())
	_root_box.add_child(UiKit.button("Back", _show_main))

func _play_solo() -> void:
	_commit_seed()
	Net.play_offline()
	_enter_world()
