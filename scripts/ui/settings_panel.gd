class_name SettingsPanel
extends VBoxContainer

signal closed

var only: StringName = &""

const SECTION_TITLES := {
	"video": "Video",
	"controls": "Controls",
	"audio": "Audio",
	"multiplayer": "Profile",
	"developer": "Developer",
}

func _ready() -> void:
	add_theme_constant_override("separation", 10)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for section in sections():
		if only != &"" and section != only:
			continue
		var page := VBoxContainer.new()
		page.name = SECTION_TITLES.get(section, str(section).capitalize())
		page.add_theme_constant_override("separation", 12)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 12)
		for key in GameSettings.SCHEMA[section]:
			inner.add_child(_build_row(section, key))
		if section == "controls":
			inner.add_child(UiKit.spacer(6))
			inner.add_child(HazoKeysPanel.new())
		inner.add_child(UiKit.spacer(6))
		inner.add_child(UiKit.button("Reset %s to defaults"
				% SECTION_TITLES.get(section, section),
				_reset.bind(section), 220))
		page.add_child(UiKit.scroll(inner))
		tabs.add_child(page)
	if only != &"" and tabs.get_child_count() == 1:
		var page := tabs.get_child(0) as Control
		tabs.remove_child(page)
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.visible = true
		add_child(page)
		tabs.free()
	else:
		add_child(tabs)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_child(UiKit.button("Back", func(): closed.emit(), 140))
	add_child(footer)

static func sections() -> Array:
	var out := []
	for section in GameSettings.SCHEMA:
		if section == "developer" and not HazoDev.is_dev():
			continue
		if section == "multiplayer" and not OS.get_environment("HAZO_ACCOUNT_NAME").strip_edges().is_empty():
			continue
		out.append(section)
	return out

func _build_row(section: StringName, key: StringName) -> Control:
	var spec: Dictionary = GameSettings.SCHEMA[section][key]
	var value: Variant = GameSettings.get_value(section, key)
	var hint: String = spec.get("hint", "")
	var apply := func(v): GameSettings.set_value(section, key, v)
	var control: Control

	match spec["type"]:
		"bool":
			control = UiKit.checkbox(bool(value), apply)
		"enum":
			control = UiKit.dropdown(spec["options"], int(value), apply)
		"string":
			control = UiKit.text_field(str(value), int(spec.get("max_length", 32)), apply)
		"int", "float":
			control = UiKit.slider(float(value), float(spec["min"]), float(spec["max"]),
					float(spec["step"]), spec.get("suffix", ""), apply)
		_:
			control = Label.new()
	return UiKit.row(spec["label"], control, hint)

func _reset(section: StringName) -> void:
	GameSettings.reset_section(section)
	for c in get_children():
		c.queue_free()
	await get_tree().process_frame
	_ready()
