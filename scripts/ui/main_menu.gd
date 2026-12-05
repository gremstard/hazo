class_name MainMenu
extends Control

const WORLD := "res://levels/world.tscn"

var _last_address: String = "127.0.0.1"
var _settings_panel: SettingsPanel
var _root_box: VBoxContainer

func _ready() -> void:
	if "--server" in OS.get_cmdline_user_args():
		_start_dedicated.call_deferred()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play="):
			var w := HazoWorldFile.load_file(HazoWorldFile.DIR.path_join(
					a.trim_prefix("--play=") + "." + HazoWorldFile.EXT))
			if w != null:
				_play_world.call_deferred(w)
				return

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
	panel.custom_minimum_size = Vector2(760, 600)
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
	_root_box.add_child(UiKit.spacer(30))
	_root_box.add_child(UiKit.button("Singleplayer", _show_singleplayer))
	_root_box.add_child(UiKit.button("Online", _show_online))
	_root_box.add_child(UiKit.button("Settings", _show_settings))
	_root_box.add_child(UiKit.button("Credits", _show_credits))
	_root_box.add_child(UiKit.button("Quit", func(): get_tree().quit()))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_box.add_child(fill)
	_root_box.add_child(UiKit.caption(HazoVersion.pretty()))

func _show_singleplayer() -> void:
	_clear()
	_root_box.add_child(UiKit.title("Singleplayer", 32))

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	var worlds := HazoWorldFile.list()
	for w in worlds:
		list.add_child(_world_row(w))
	_root_box.add_child(UiKit.scroll(list))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.add_child(UiKit.button("New world", _show_create, 200))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(gap)
	buttons.add_child(UiKit.button("Back", _show_main, 140))
	_root_box.add_child(buttons)
	if worlds.is_empty():
		(buttons.get_child(0) as Button).grab_focus.call_deferred()

func _world_row(w: HazoWorldFile) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiKit.panel_style(Color(1, 1, 1, 0.04), 6))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	var name_label := UiKit.title(w.name, 19)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(name_label)
	text.add_child(UiKit.caption("%s  ·  %s  ·  %s" % [
			HazoWorldFile.MAP_TYPE_NAMES[w.resolved_map_type()],
			HazoGameType.rules(w.game_type)["name"], _ago(maxi(w.last_played, w.created))]))
	line.add_child(text)

	line.add_child(UiKit.button("Play", func(): _play_world(w), 110))
	var del := UiKit.button("✕", Callable(), 46)
	del.tooltip_text = "Delete"
	var armed := [false]
	del.pressed.connect(func():
		if armed[0]:
			w.delete()
			_show_singleplayer()
		else:
			armed[0] = true
			del.text = "Delete"
			del.custom_minimum_size.x = 90
			del.add_theme_color_override("font_color", Color(0.95, 0.4, 0.35)))
	del.focus_exited.connect(func():
		armed[0] = false
		del.text = "✕"
		del.custom_minimum_size.x = 46
		del.remove_theme_color_override("font_color"))
	line.add_child(del)
	return row

static func _ago(unix: int) -> String:
	if unix <= 0:
		return ""
	var s := int(Time.get_unix_time_from_system()) - unix
	if s < 90:
		return "just now"
	if s < 3600:
		return "%d min ago" % (s / 60)
	if s < 86400 * 2:
		return "%d h ago" % (s / 3600)
	return "%d days ago" % (s / 86400)

func _show_create() -> void:
	_clear()
	_root_box.add_child(UiKit.title("New world", 32))

	var w := HazoWorldFile.new()
	w.seed_text = HazoWorldFile.random_seed_text()
	w.name = _unused_name()

	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 12)

	var name_field := LineEdit.new()
	name_field.text = w.name
	name_field.max_length = 40
	name_field.text_changed.connect(func(t: String): w.name = t.strip_edges())
	form.add_child(UiKit.row("Name", name_field))

	var rolls := UiKit.caption("")
	var map_pick: OptionButton
	var refresh := func():
		rolls.text = HazoWorldFile.MAP_TYPE_NAMES[HazoWorldFile.seed_map_type(w.seed_text)] \
				if w.map_type == HazoWorldFile.MapType.FROM_SEED else ""
	var seed_field := LineEdit.new()
	seed_field.text = w.seed_text
	seed_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_field.text_changed.connect(func(t: String):
		w.seed_text = t
		refresh.call())
	var seed_line := HBoxContainer.new()
	seed_line.add_theme_constant_override("separation", 10)
	seed_line.add_child(seed_field)
	seed_line.add_child(UiKit.button("Random", func():
		w.seed_text = HazoWorldFile.random_seed_text()
		seed_field.text = w.seed_text
		refresh.call(), 110))
	var seed_row := UiKit.row("Seed", seed_line)
	seed_row.add_child(rolls)
	rolls.custom_minimum_size = Vector2(0, 0)
	rolls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	form.add_child(seed_row)

	var map_names: Array = ["From seed"]
	for t in HazoWorldFile.MAP_TYPE_COUNT:
		map_names.append(HazoWorldFile.MAP_TYPE_NAMES[t])
	map_pick = UiKit.dropdown(map_names, 0, func(i: int):
		w.map_type = i - 1
		refresh.call())
	form.add_child(UiKit.row("Map", map_pick))

	var types: Array = []
	for t in [HazoGameType.Type.LOCAL, HazoGameType.Type.PRIVATE, HazoGameType.Type.PUBLIC]:
		types.append(HazoGameType.display_name(t))
	var day_names: Array = []
	for m in HazoWorldFile.DAY_LENGTHS:
		day_names.append("%d min" % m)
	var day_pick := UiKit.dropdown(day_names,
			HazoWorldFile.DAY_LENGTHS.find(HazoWorldFile.DEFAULT_DAY_LENGTH),
			func(i: int): w.day_minutes = HazoWorldFile.DAY_LENGTHS[i])
	var lock_day := func():
		var shared := w.uses_shared_clock()
		day_pick.disabled = shared
		if shared:
			day_pick.selected = HazoWorldFile.DAY_LENGTHS.find(HazoWorldFile.SHARED_CYCLE_MINUTES)
		else:
			day_pick.selected = HazoWorldFile.DAY_LENGTHS.find(w.day_minutes)
	form.add_child(UiKit.row("Rules", UiKit.dropdown(types, 0, func(i: int):
		w.game_type = i + 1
		lock_day.call())))
	form.add_child(UiKit.row("Day length", day_pick))
	form.add_child(UiKit.row("Fall damage", UiKit.checkbox(w.fall_damage,
			func(v: bool): w.fall_damage = v)))
	form.add_child(UiKit.row("Map detail", UiKit.dropdown(HazoWorldFile.MAP_DETAIL_NAMES,
			w.map_detail, func(i: int): w.map_detail = i)))
	refresh.call()
	_root_box.add_child(UiKit.scroll(form))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.add_child(UiKit.button("Create", func():
		if w.name.is_empty():
			w.name = _unused_name()
		if w.seed_text.strip_edges().is_empty():
			w.seed_text = HazoWorldFile.random_seed_text()
		if w.uses_shared_clock():
			w.day_minutes = HazoWorldFile.SHARED_CYCLE_MINUTES
		w.save()
		_play_world(w), 200))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(gap)
	buttons.add_child(UiKit.button("Back", _show_singleplayer, 140))
	_root_box.add_child(buttons)
	name_field.grab_focus.call_deferred()
	name_field.select_all.call_deferred()

func _unused_name() -> String:
	var taken := {}
	for w in HazoWorldFile.list():
		taken[w.name] = true
	var n := 1
	while taken.has("World %d" % n):
		n += 1
	return "World %d" % n

func _play_world(w: HazoWorldFile) -> void:
	HazoWorldFile.current = w
	Net.play_offline()
	_enter_world(w.name, HazoWorldFile.MAP_TYPE_NAMES[w.resolved_map_type()])

func _show_online() -> void:
	_clear()
	_root_box.add_child(UiKit.title("Online", 32))
	_root_box.add_child(UiKit.spacer(8))

	var addr_field := LineEdit.new()
	addr_field.text = _last_address
	addr_field.placeholder_text = "address:port"
	addr_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_box.add_child(UiKit.row("Server", addr_field))

	var msg := UiKit.caption("")
	_root_box.add_child(msg)
	if not Net.status.is_connected(msg.set_text):
		Net.status.connect(msg.set_text)

	var join := func():
		var text := addr_field.text.strip_edges()
		if text.is_empty():
			return
		_last_address = text
		var host := text
		var port := Net.DEFAULT_PORT
		if text.count(":") == 1:
			host = text.get_slice(":", 0)
			port = text.get_slice(":", 1).to_int()
		if Net.join(host, port) == OK:
			_await_join(msg)
	addr_field.text_submitted.connect(func(_t): join.call())

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_box.add_child(fill)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.add_child(UiKit.button("Join", join, 200))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(gap)
	buttons.add_child(UiKit.button("Back", func():
		Net.leave()
		_show_main(), 140))
	_root_box.add_child(buttons)

func _await_join(msg: Label) -> void:
	var waited := 0.0
	while waited < 12.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if not multiplayer.has_multiplayer_peer():
			return
		if Net.joined:
			Net.request_world_config.rpc_id(1)
			var cfg_wait := 0.0
			while Net.world_config.is_empty() and cfg_wait < 10.0:
				await get_tree().process_frame
				cfg_wait += get_process_delta_time()
			var w := HazoWorldFile.active()
			_enter_world(w.name, HazoWorldFile.MAP_TYPE_NAMES[w.resolved_map_type()])
			return
	msg.text = "Timed out"
	Net.leave()

func _enter_world(world_name: String, subtitle: String) -> void:
	HazoLoading.enter(get_tree(), WORLD, world_name, subtitle)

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

func _start_dedicated() -> void:
	var opts := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			opts[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	var world_name: String = opts.get("world", "server")
	var path := HazoWorldFile.DIR.path_join(world_name + "." + HazoWorldFile.EXT)
	var w := HazoWorldFile.load_file(path)
	if w == null:
		w = HazoWorldFile.new()
		w.name = world_name
		w.path = path
		w.seed_text = opts.get("seed", HazoWorldFile.random_seed_text())
		w.game_type = clampi(int(opts.get("type", "3")), 2, 3)
		w.day_minutes = HazoWorldFile.SHARED_CYCLE_MINUTES
		if opts.has("fall-damage"):
			w.fall_damage = not (str(opts["fall-damage"]).to_lower() in ["off", "0", "false", "no"])
		if opts.has("map"):
			for t in HazoWorldFile.MAP_TYPE_NAMES:
				if str(HazoWorldFile.MAP_TYPE_NAMES[t]).to_lower().replace(" ", "") \
						== str(opts["map"]).to_lower().replace(" ", "").replace("-", ""):
					w.map_type = t
		w.save()
	HazoWorldFile.current = w
	var type := w.game_type if w.game_type != HazoGameType.Type.LOCAL else HazoGameType.Type.PUBLIC
	Net.dedicated = true
	Net.status.connect(func(line: String): print("HAZO server: " + line))
	Net.chat_line.connect(func(line: String): print("HAZO chat: " + line))
	var port := int(opts.get("port", str(Net.DEFAULT_PORT)))
	if Net.host(port, type) != OK:
		push_error("HAZO server: could not open port %d" % port)
		get_tree().quit(1)
		return
	print("HAZO server: '%s' (%s, seed '%s', %s) on port %d" % [w.name,
			HazoWorldFile.MAP_TYPE_NAMES[w.resolved_map_type()], w.seed_text,
			HazoGameType.display_name(type), port])
	get_tree().change_scene_to_file(WORLD)
