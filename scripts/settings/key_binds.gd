class_name HazoKeys
extends RefCounted

const PATH := "user://keys.cfg"

const ACTIONS := [
	[&"move_forward", "Forward"], [&"move_back", "Back"],
	[&"move_left", "Left"], [&"move_right", "Right"],
	[&"jump", "Jump / run"], [&"gear_up", "Jog / sprint"],
	[&"crouch_hold", "Crouch (hold)"], [&"crouch_toggle", "Crouch (toggle)"],
	[&"crawl", "Crawl (toggle)"], [&"roll", "Roll"],
	[&"use_primary", "Use"], [&"use_secondary", "Use (other)"], [&"reload", "Reload"],
	[&"block", "Guard / take all"], [&"interact", "Interact"],
	[&"inventory", "Inventory"], [&"crafting", "Crafting"], [&"open_map", "Map"],
	[&"chat_open", "Chat"], [&"chat_area", "Area chat"], [&"voice", "Push to talk"],
	[&"show_roster", "Players"],
]
const FIXED := [["Hotbar slot", "1 - 9"], ["Menu / back", "Esc"]]

static func apply() -> void:
	InputMap.load_from_project_settings()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for a in ACTIONS:
		var e := _event(cfg.get_value("keys", str(a[0]))) if cfg.has_section_key("keys", str(a[0])) else null
		if e != null:
			_bind_one(a[0], e)

static func current(action: StringName) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			return e
	return null

static func bind(action: StringName, event: InputEvent) -> StringName:
	var old := current(action)
	var swapped := &""
	for a in ACTIONS:
		if a[0] != action and same(current(a[0]), event):
			swapped = a[0]
			if old != null:
				_bind_one(a[0], old)
			else:
				InputMap.action_erase_events(a[0])
	_bind_one(action, event)
	save()
	return swapped

static func reset() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	apply()

static func save() -> void:
	var cfg := ConfigFile.new()
	var defaults := _defaults()
	for a in ACTIONS:
		var e := current(a[0])
		if e != null and not same(e, defaults.get(a[0])):
			cfg.set_value("keys", str(a[0]), _code(e))
	cfg.save(PATH)

static func name_of(e: InputEvent) -> String:
	if e is InputEventKey:
		var k := e as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if code == KEY_NONE:
			return "-"
		if DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_keycode_from_physical(code)
		return OS.get_keycode_string(code)
	if e is InputEventMouseButton:
		return "Mouse %d" % (e as InputEventMouseButton).button_index
	return "-"

static func same(a: InputEvent, b: InputEvent) -> bool:
	if a == null or b == null:
		return false
	return _code(a) == _code(b)

static func _bind_one(action: StringName, e: InputEvent) -> void:
	if not InputMap.has_action(action):
		return
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, e)

static func _code(e: InputEvent) -> Array:
	if e is InputEventKey:
		var k := e as InputEventKey
		return ["key", int(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)]
	if e is InputEventMouseButton:
		return ["mouse", int((e as InputEventMouseButton).button_index)]
	return []

static func _event(v: Variant) -> InputEvent:
	if not (v is Array) or (v as Array).size() != 2:
		return null
	if v[0] == "key":
		var k := InputEventKey.new()
		k.physical_keycode = int(v[1]) as Key
		return k
	if v[0] == "mouse":
		var m := InputEventMouseButton.new()
		m.button_index = int(v[1]) as MouseButton
		return m
	return null

static func _defaults() -> Dictionary:
	var out := {}
	for a in ACTIONS:
		var setting: Variant = ProjectSettings.get_setting("input/" + str(a[0]))
		if setting is Dictionary:
			for e in setting.get("events", []):
				if e is InputEventKey or e is InputEventMouseButton:
					out[a[0]] = e
					break
	return out
