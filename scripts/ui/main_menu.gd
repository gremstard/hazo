class_name MainMenu
extends Control

const WORLD := "res://levels/world.tscn"
const LOGO := "res://assets/hazo_splash.png"
const SERVERS := "user://servers.cfg"
const MOD_TOPIC := "hazo-mod"

var _settings_panel: SettingsPanel
var _root_box: VBoxContainer
var _stage: CenterContainer
var _path: Label
var _back := Callable()

func _ready() -> void:
	HazoMods.load_all()
	if "--server" in OS.get_cmdline_user_args():
		_start_dedicated.call_deferred()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play="):
			var w := HazoWorldFile.load_file(HazoWorldFile.DIR.path_join(
					a.trim_prefix("--play=") + "." + HazoWorldFile.EXT))
			if w != null:
				HazoCodex.recording = true
				_play_world.call_deferred(w)
				return

	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	HazoCodex.recording = true
	Music.play(HazoMusic.MENU, true)
	_build_frame()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot(a.trim_prefix("--shot="))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--menu="):
			var screens := {"play": _show_play, "other": _show_other,
					"settings": _show_settings, "singleplayer": _show_singleplayer,
					"servers": _show_my_servers, "mods": _show_mods, "codex": _show_codex,
					"credits": _show_credits, "create": _show_create,
					"video": _show_settings_section.bind(&"video")}
			var f: Callable = screens.get(a.trim_prefix("--menu="), _show_main)
			f.call()
			return
	_show_main()

func _shot(path: String) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()

func _build_frame() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	add_child(margin)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 10)
	margin.add_child(frame)

	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 220)
	var t := UiKit.title("HAZO", 150)
	t.add_theme_font_override("font", UiKit.title_font())
	t.add_theme_font_size_override("font_size", 154)
	header.add_child(_logo(150))
	header.add_child(t)
	header.add_child(_logo(150))
	frame.add_child(header)

	_path = UiKit.title("", 26)
	_path.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_path.add_theme_color_override("font_color", UiKit.DIM)
	frame.add_child(_path)

	_stage = CenterContainer.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_stage)

	var bottom := HBoxContainer.new()
	frame.add_child(bottom)
	var made := UiKit.caption("made with Claude")
	made.add_theme_color_override("font_color", UiKit.DIM)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.size_flags_stretch_ratio = 1.0
	made.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(made)
	var ver := UiKit.title(HazoVersion.pretty() + ("  ·  offline" if HazoOffline.on() else ""), 26)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(ver)
	var right := Control.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(right)
	var mark := HazoClaudeMark.new()
	mark.custom_minimum_size = Vector2(26, 26)
	mark.size = Vector2(26, 26)
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	right.add_child(mark)

func _logo(h: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(LOGO)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(h, h)
	return r

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and _back.is_valid():
		get_viewport().set_input_as_handled()
		_back.call()

func _show(path: Array, content: Control, back: Callable) -> void:
	for c in _stage.get_children():
		_stage.remove_child(c)
		c.queue_free()
	_settings_panel = null
	_path.text = "" if path.is_empty() else "> " + " > ".join(path)
	_back = back
	_stage.add_child(content)

func _page(path: Array, back: Callable) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 600)
	_root_box = VBoxContainer.new()
	_root_box.add_theme_constant_override("separation", 14)
	panel.add_child(_root_box)
	_show(path, panel, back)
	return _root_box

func _list(path: Array, entries: Array, back: Callable) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	for e in entries:
		var b := UiKit.button(e[0], e[1] if e[1] is Callable else Callable(), 480)
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size", 21)
		b.disabled = not (e[1] is Callable)
		col.add_child(b)
	var back_b := UiKit.button("Back", back, 480)
	back_b.custom_minimum_size.y = 46
	col.add_child(UiKit.spacer(8))
	col.add_child(back_b)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(500, minf(entries.size() * 72 + 70, 520))
	sc.add_child(col)
	_show(path, sc, back)
	var first := col.get_child(0) as Button
	if first != null and not first.disabled:
		first.grab_focus.call_deferred()

func _show_main() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	var buttons := [["Play", UiKit.NEON_RED, _show_play],
			["Other", UiKit.NEON_ORANGE, _show_other],
			["Settings", UiKit.NEON_GREEN, _show_settings],
			["Quit", UiKit.NEON_BLUE, func(): get_tree().quit()]]
	for b in buttons:
		var btn := UiKit.color_button(b[0], b[1], b[2], 36)
		btn.custom_minimum_size = Vector2(230, 400)
		row.add_child(btn)
	_show([], row, Callable())
	(row.get_child(0) as Button).grab_focus.call_deferred()

func _show_play() -> void:
	if HazoOffline.on():
		_list(["play"], [["Singleplayer", _show_singleplayer]], _show_main)
		return
	_list(["play"], [["Singleplayer", _show_singleplayer], ["Servers", null],
			["My Servers", _show_my_servers]], _show_main)

func _show_other() -> void:
	var entries := [] if HazoOffline.on() else [["Mods", _show_mods]]
	for w in HazoMods.worlds:
		entries.append([str(w["name"]), func():
			HazoCodex.recording = true
			_play_world(HazoMods.world_file(w))])
	entries.append(["Codex", _show_codex])
	entries.append(["Credits", _show_credits])
	_list(["other"], entries, _show_main)

func _show_settings() -> void:
	var entries := []
	for section in SettingsPanel.sections():
		entries.append([SettingsPanel.SECTION_TITLES.get(section, str(section).capitalize()),
				_show_settings_section.bind(section)])
	_list(["settings"], entries, _show_main)

func _show_settings_section(section: StringName) -> void:
	var title: String = SettingsPanel.SECTION_TITLES.get(section, str(section).capitalize())
	_page(["settings", title.to_lower()], _show_settings)
	_settings_panel = SettingsPanel.new()
	_settings_panel.only = section
	_settings_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_panel.closed.connect(_show_settings)
	_root_box.add_child(_settings_panel)

func _show_singleplayer() -> void:
	_page(["play", "singleplayer"], _show_play)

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
	buttons.add_child(UiKit.button("Back", _show_play, 140))
	_root_box.add_child(buttons)
	if worlds.is_empty():
		(buttons.get_child(0) as Button).grab_focus.call_deferred()

func _world_row(w: HazoWorldFile) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.03),
			Color(UiKit.TEXT, 0.18), 1, 14, 8))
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
	line.add_child(_delete_button(func():
		w.delete()
		_show_singleplayer()))
	return row

func _delete_button(on_delete: Callable) -> Button:
	var del := UiKit.button("✕", Callable(), 46)
	del.tooltip_text = "Delete"
	var armed := [false]
	del.pressed.connect(func():
		if armed[0]:
			on_delete.call()
		else:
			armed[0] = true
			del.text = "Delete"
			del.custom_minimum_size.x = 100
			del.add_theme_color_override("font_color", UiKit.NEON_RED))
	del.focus_exited.connect(func():
		armed[0] = false
		del.text = "✕"
		del.custom_minimum_size.x = 46
		del.remove_theme_color_override("font_color"))
	return del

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
	_page(["play", "singleplayer", "new world"], _show_singleplayer)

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

	var day_names: Array = []
	for m in HazoWorldFile.DAY_LENGTHS:
		day_names.append("%d min" % m)
	var day_pick := UiKit.dropdown(day_names,
			HazoWorldFile.DAY_LENGTHS.find(HazoWorldFile.DEFAULT_DAY_LENGTH),
			func(i: int): w.day_minutes = HazoWorldFile.DAY_LENGTHS[i])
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
		HazoCodex.add("worlds_made", 1)
		HazoCodex.first("world", "First world: " + w.name)
		HazoCodex.save()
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
	_enter_world(w.name, "Flat" if w.flat else HazoWorldFile.MAP_TYPE_NAMES[w.resolved_map_type()])

static func saved_servers() -> Array:
	var c := ConfigFile.new()
	c.load(SERVERS)
	var list: Array = c.get_value("servers", "list", [])
	list.sort_custom(func(a, b): return int(a.get("last", 0)) > int(b.get("last", 0)))
	return list

static func _save_servers(list: Array) -> void:
	var c := ConfigFile.new()
	c.set_value("servers", "list", list)
	c.save(SERVERS)

static func remember_server(address: String) -> void:
	var list := saved_servers().filter(func(s): return s.get("address", "") != address)
	list.push_front({"address": address, "last": int(Time.get_unix_time_from_system())})
	_save_servers(list)

func _show_my_servers() -> void:
	_page(["play", "my servers"], _show_play)

	var msg := UiKit.caption("")
	if not Net.status.is_connected(msg.set_text):
		Net.status.connect(msg.set_text)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	for s in saved_servers():
		var address: String = s.get("address", "")
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.03),
				Color(UiKit.TEXT, 0.18), 1, 14, 8))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		text.add_child(UiKit.title(address, 19))
		text.add_child(UiKit.caption(_ago(int(s.get("last", 0)))))
		line.add_child(text)
		line.add_child(UiKit.button("Join", _join.bind(address, msg), 110))
		line.add_child(_delete_button(func():
			_save_servers(saved_servers().filter(func(x): return x.get("address", "") != address))
			_show_my_servers()))
		row.add_child(line)
		list.add_child(row)
	_root_box.add_child(UiKit.scroll(list))

	var addr_field := LineEdit.new()
	addr_field.placeholder_text = "address:port"
	addr_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr_field.text_submitted.connect(func(t: String): _join(t, msg))
	var add := HBoxContainer.new()
	add.add_theme_constant_override("separation", 10)
	add.add_child(addr_field)
	add.add_child(UiKit.button("Join", func(): _join(addr_field.text, msg), 110))
	_root_box.add_child(add)
	_root_box.add_child(msg)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_child(UiKit.button("Back", func():
		Net.leave()
		_show_play(), 140))
	_root_box.add_child(buttons)
	if saved_servers().is_empty():
		addr_field.grab_focus.call_deferred()

func _join(address: String, msg: Label) -> void:
	var text := address.strip_edges()
	if text.is_empty():
		return
	var host := text
	var port := Net.DEFAULT_PORT
	if text.count(":") == 1:
		host = text.get_slice(":", 0)
		port = text.get_slice(":", 1).to_int()
	if Net.join(host, port) == OK:
		_await_join(msg, text)

func _await_join(msg: Label, address: String) -> void:
	var waited := 0.0
	while waited < 12.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if not multiplayer.has_multiplayer_peer():
			return
		if Net.joined:
			remember_server(address)
			HazoCodex.first("server", "First server: " + address)
			HazoCodex.save()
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

func _show_mods() -> void:
	_page(["other", "mods"], _show_other)
	var field := LineEdit.new()
	field.placeholder_text = "search"
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status := UiKit.caption("")
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	var http := HTTPRequest.new()
	http.timeout = 12.0
	_root_box.add_child(http)

	var search := func():
		for c in list.get_children():
			c.queue_free()
		status.text = "Searching"
		var q := ("topic:%s %s" % [MOD_TOPIC, field.text.strip_edges()]).strip_edges()
		http.cancel_request()
		var url := "https://api.github.com/search/repositories?q=%s&sort=stars&per_page=40" % q.uri_encode()
		if http.request(url, ["User-Agent: HAZO", "Accept: application/vnd.github+json"]) != OK:
			status.text = "Offline"
	http.request_completed.connect(func(result: int, code: int, _h, body: PackedByteArray):
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			status.text = "Offline" if result != HTTPRequest.RESULT_SUCCESS else "GitHub %d" % code
			return
		var data = JSON.parse_string(body.get_string_from_utf8())
		var items: Array = data.get("items", []) if data is Dictionary else []
		status.text = "%d found" % items.size()
		for it in items:
			list.add_child(_mod_row(it)))
	field.text_submitted.connect(func(_t): search.call())

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(field)
	top.add_child(UiKit.button("Search", func(): search.call(), 120))
	_root_box.add_child(top)
	_root_box.add_child(UiKit.title("INSTALLED", 18))
	if HazoMods.mods.is_empty():
		_root_box.add_child(UiKit.caption("None. Put a mod's folder in the mods folder and restart."))
	for m in HazoMods.mods:
		var line := "%s %s" % [m["name"], m["version"]]
		if not str(m["error"]).is_empty():
			line += "  -  not loaded: " + str(m["error"])
		elif not str(m["description"]).is_empty():
			line += "  -  " + str(m["description"])
		_root_box.add_child(UiKit.caption(line))
	_root_box.add_child(UiKit.title("ON GITHUB", 18))
	_root_box.add_child(status)
	_root_box.add_child(UiKit.scroll(list))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	buttons.add_child(UiKit.button("Open mods folder", func(): OS.shell_open(HazoMods.folder()), 260))
	buttons.add_child(UiKit.button("Back", _show_other, 140))
	_root_box.add_child(buttons)
	search.call()

func _mod_row(it: Dictionary) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.03),
			Color(UiKit.TEXT, 0.18), 1, 14, 8))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	text.add_child(UiKit.title(str(it.get("full_name", "")), 18))
	var desc = it.get("description")
	if desc is String and not desc.is_empty():
		text.add_child(UiKit.caption(desc))
	line.add_child(text)
	line.add_child(UiKit.title("★ %d" % int(it.get("stargazers_count", 0)), 15))
	var url := str(it.get("html_url", ""))
	line.add_child(UiKit.button("Open", func(): OS.shell_open(url), 100))
	row.add_child(line)
	return row

func _show_codex(record := false) -> void:
	_page(["other", "codex"], _show_other)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	for t in [["Wiki", false], ["Record", true]]:
		var b := UiKit.button(t[0], _show_codex.bind(t[1]), 150)
		b.disabled = t[1] == record
		tabs.add_child(b)
	_root_box.add_child(tabs)
	if not record:
		_root_box.add_child(HazoCodexWiki.new())
		var back := HBoxContainer.new()
		back.alignment = BoxContainer.ALIGNMENT_END
		back.add_child(UiKit.button("Back", _show_other, 140))
		_root_box.add_child(back)
		return
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 4)
	stats.custom_minimum_size.x = 430
	stats.add_child(UiKit.title("STATS", 20))
	var lines := [["Time played", _duration(HazoCodex.stat("play_seconds"))],
			["On foot", _distance(HazoCodex.stat("walked_m"))],
			["Swum", _distance(HazoCodex.stat("swum_m"))],
			["Deepest dive", "%.1f m" % HazoCodex.stat("deepest_m")],
			["Items gained", str(int(HazoCodex.stat("items_gained")))],
			["Crafted", str(int(HazoCodex.stat("crafted")))],
			["Worlds made", str(int(HazoCodex.stat("worlds_made")))],
			["Deaths", str(int(HazoCodex.stat("deaths")))]]
	for k in HazoCodex.stat_keys():
		if k.begins_with("death:"):
			lines.append(["  " + k.trim_prefix("death:"), str(int(HazoCodex.stat(k)))])
	for l in lines:
		var lab := UiKit.title(UiKit.leader(l[0], l[1], 38), 16)
		lab.add_theme_color_override("font_color", UiKit.WHITE)
		stats.add_child(lab)
	cols.add_child(stats)

	var log_box := VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 4)
	log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_box.add_child(UiKit.title("LOGBOOK", 20))
	var entries := VBoxContainer.new()
	entries.add_theme_constant_override("separation", 2)
	for e in HazoCodex.logbook():
		var when := Time.get_date_string_from_unix_time(int(e[0]))
		var lab := UiKit.title("%s  %s" % [when, e[1]], 15)
		lab.add_theme_color_override("font_color", UiKit.WHITE)
		entries.add_child(lab)
	if HazoCodex.logbook().is_empty():
		entries.add_child(UiKit.caption("-"))
	log_box.add_child(UiKit.scroll(entries))
	cols.add_child(log_box)
	_root_box.add_child(cols)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_child(UiKit.button("Back", _show_other, 140))
	_root_box.add_child(buttons)

static func _duration(s: float) -> String:
	var m := int(s / 60.0)
	return "%d h %d min" % [m / 60, m % 60] if m >= 60 else "%d min" % m

static func _distance(m: float) -> String:
	return "%.2f km" % (m / 1000.0) if m >= 1000.0 else "%d m" % int(m)

func _show_credits() -> void:
	_page(["other", "credits"], _show_other)
	_root_box.add_child(HazoCredits.build())
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_child(UiKit.button("Back", _show_other, 140))
	_root_box.add_child(buttons)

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
		w.game_type = HazoGameType.Type.PUBLIC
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
	Net.dedicated = true
	Net.status.connect(func(line: String): print("HAZO server: " + line))
	Net.chat_line.connect(func(line: String): print("HAZO chat: " + line))
	var port := int(opts.get("port", str(Net.DEFAULT_PORT)))
	if Net.host(port) != OK:
		push_error("HAZO server: could not open port %d" % port)
		get_tree().quit(1)
		return
	print("HAZO server: '%s' (%s, seed '%s', %s) on port %d" % [w.name,
			HazoWorldFile.MAP_TYPE_NAMES[w.resolved_map_type()], w.seed_text,
			HazoGameType.display_name(HazoGameType.Type.PUBLIC), port])
	get_tree().change_scene_to_file(WORLD)
