class_name DevMenu
extends CanvasLayer

const BIOMES_PATH := "res://resources/biomes.tres"

@export var world: Node3D

var _stats: Label
var _panel: PanelContainer
var _box: VBoxContainer
var _open := false
var _dirty := false
var _edited: HazoBiomes

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(0, 0, 0, 0.5), 4))
	stats_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 13)
	_stats.add_theme_color_override("font_color", UiKit.TEXT)
	stats_panel.add_child(_stats)
	left.add_child(stats_panel)
	root.add_child(left)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spacer)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	_panel.custom_minimum_size = Vector2(430, 0)
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_panel)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_panel.add_child(_box)

	_build()
	_set_open(false)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_F1:
		_set_open(not _open)
		get_viewport().set_input_as_handled()

func _set_open(open: bool) -> void:
	_open = open
	_panel.visible = open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _build() -> void:
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)

	_box.add_child(UiKit.title("Dev", 26))
	_box.add_child(UiKit.caption("F1 closes. Changes are saved to the biome resource and the world is rebuilt."))

	_edited = load(BIOMES_PATH) if ResourceLoader.exists(BIOMES_PATH) else HazoBiomes.new()
	if world != null and world.get("biomes") != null:
		_edited = world.get("biomes")

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	for p in _edited.get_property_list():
		if not (p["usage"] & PROPERTY_USAGE_EDITOR):
			continue
		var name: String = p["name"]
		if name.begins_with("_") or name == "resource_name" or name == "script":
			continue
		var row := _build_row(name, p["type"])
		if row != null:
			inner.add_child(row)
	_box.add_child(UiKit.scroll(inner))

	_box.add_child(UiKit.button("Apply and rebuild world", _apply))

	var grid := GridContainer.new()
	grid.columns = 3
	for b in [["Hurt 20", func(v): v.damage(20.0, "dev")],
			["Kill", func(v): v.p.die("dev")],
			["Break leg", func(v): v.add_status(HazoVitals.Status.BROKEN_LEG, 45.0)],
			["Poison", func(v): v.add_status(HazoVitals.Status.POISON, 20.0)],
			["Radiation", func(v): v.add_status(HazoVitals.Status.RADIATION, 30.0)],
			["Bleed", func(v): v.add_status(HazoVitals.Status.BLEEDING, v.cfg.bleed_seconds)],
			["Starve", func(v):
				v.p.net_food = 0.5
				v.p.net_water = 0.5],
			["Drain stamina", func(v): v.spend(200.0)],
			["Heal", func(v): v.reset(false)]]:
		var act: Callable = b[1]
		grid.add_child(UiKit.button(b[0], func():
			var pl = world.get("player") if world != null else null
			if pl != null and pl.get("vitals") != null:
				act.call(pl.vitals), 130))
	_box.add_child(grid)

func _build_row(property: String, type: int) -> Control:
	var value: Variant = _edited.get(property)
	var label := property.capitalize()
	match type:
		TYPE_BOOL:
			return UiKit.row(label, UiKit.checkbox(bool(value),
					func(v): _edited.set(property, v); _dirty = true))
		TYPE_INT:
			return UiKit.row(label, UiKit.slider(float(value), 0.0,
					maxf(float(value) * 3.0, 100.0), 1.0, "",
					func(v): _edited.set(property, int(v)); _dirty = true))
		TYPE_FLOAT:
			var v := float(value)
			var lo: float = minf(0.0, v * 2.0) if v < 0.0 else 0.0
			var hi: float = maxf(absf(v) * 3.0, 1.0)
			var step: float = 0.01 if hi <= 2.0 else 1.0
			return UiKit.row(label, UiKit.slider(v, lo, hi, step, "",
					func(nv): _edited.set(property, nv); _dirty = true))
	return null

func _apply() -> void:
	ResourceSaver.save(_edited, BIOMES_PATH)
	get_tree().paused = false
	get_tree().reload_current_scene()

static func biome_line(b: HazoBiomes, pos: Vector3) -> String:
	var names := HazoBiomes.Biome.keys()
	var w := b.weights(pos.x, pos.z)
	var first := int(w[HazoBiomes.W_FIRST])
	var line := str(names[first])
	if w[HazoBiomes.W_HYBRID] > 0.05 and int(w[HazoBiomes.W_PARTNER]) >= 0:
		line += " + %s hybrid %d%%" % [names[int(w[HazoBiomes.W_PARTNER])],
				roundi(float(w[HazoBiomes.W_HYBRID]) * 100.0)]
	var depth := b.sea_level - b.height(pos.x, pos.z)
	if depth > 0.0:
		line = "OCEAN %.0f m deep (floor: %s)" % [depth, line]
	return line

func _process(_delta: float) -> void:
	if _stats == null:
		return
	var lines: Array[String] = []
	lines.append("FPS %d   %.1f ms" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	lines.append("draw %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if world != null:
		var p = world.get("player")
		if p != null and is_instance_valid(p) and p.is_inside_tree():
			var pos: Vector3 = p.global_position
			lines.append("pos %.0f %.0f %.0f" % [pos.x, pos.y, pos.z])
			var b = world.get("biomes")
			if b != null:
				lines.append("biome %s" % biome_line(b, pos))
	lines.append("view %d m" % GameSettings.view_distance)
	lines.append("[F1] dev menu")
	_stats.text = "\n".join(lines)
