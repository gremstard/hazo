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
var _refill: Callable
var _give_list: ItemList

func _ready() -> void:
	if not HazoDev.is_dev():
		queue_free()
		return
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 12)
	_stats.add_theme_color_override("font_color", Color.WHITE)
	_stats.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_stats.add_theme_constant_override("outline_size", 3)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stats.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stats.position.y = 4
	add_child(_stats)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	_panel.custom_minimum_size = Vector2(430, 0)
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_panel)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spacer)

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
	var was := _open
	_open = open
	_panel.visible = open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var hud := HazoInventoryHud.current
		if hud != null and not hud.icons.ready_icon.is_connected(_on_icon):
			hud.icons.ready_icon.connect(_on_icon)
		if _refill.is_valid():
			_refill.call()
	elif was:
		var hud := HazoInventoryHud.current
		if hud == null or not hud.open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_icon(id: StringName) -> void:
	if _give_list == null or HazoInventoryHud.current == null:
		return
	for i in _give_list.item_count:
		if StringName(_give_list.get_item_metadata(i)) == id:
			_give_list.set_item_icon(i, HazoInventoryHud.current.icons.icon(id))

func _build() -> void:
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)

	_box.add_child(UiKit.title("Dev", 26))
	_box.add_child(UiKit.caption("F1 closes."))
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(tabs)
	var powers := _powers_tab()
	powers.name = "Powers"
	tabs.add_child(powers)
	var survival := _survival_tab()
	survival.name = "Survival"
	tabs.add_child(survival)
	var world_tab := _world_tab()
	world_tab.name = "World"
	tabs.add_child(world_tab)

func _player() -> HazoPlayer:
	var pl = world.get("player") if world != null else null
	return pl as HazoPlayer if pl != null and is_instance_valid(pl) else null

func _powers_tab() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	if not HazoDev.powers():
		box.add_child(UiKit.caption("Powers work in singleplayer and in games you host. "
				+ "On someone else's server they'd need your account checked by it."))
		return UiKit.scroll(box)
	box.add_child(UiKit.row("Flight (Q up, E down, Shift fast)", UiKit.checkbox(false, func(v):
		var pl := _player()
		if pl != null:
			pl.dev_fly = v
			pl.velocity = Vector3.ZERO)))
	box.add_child(UiKit.row("God mode (no damage, never hungry)", UiKit.checkbox(false, func(v):
		var pl := _player()
		if pl != null and pl.vitals != null:
			pl.vitals.god = v)))
	box.add_child(UiKit.row("Instant crafting", UiKit.checkbox(HazoCrafting.dev_instant,
			func(v): HazoCrafting.dev_instant = v)))
	var dc = world.get("day_cycle") if world != null else null
	if dc != null and not dc.shared_clock:
		box.add_child(UiKit.row("Time of day", UiKit.slider(dc.time_of_day, 0.0, 1.0, 0.01, "",
				func(v): dc.time_of_day = v)))

	box.add_child(UiKit.title("Give", 20))
	var search := LineEdit.new()
	search.placeholder_text = "search items"
	box.add_child(search)
	var list := ItemList.new()
	_give_list = list
	list.fixed_icon_size = Vector2i(36, 36)
	list.custom_minimum_size = Vector2(0, 520)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(list)
	var count := SpinBox.new()
	count.min_value = 1
	count.max_value = HazoItems.STACK_MAX
	count.value = 1
	var give := func():
		var pl := _player()
		var sel := list.get_selected_items()
		if pl == null or sel.is_empty() or Net.use == null:
			return
		var id := StringName(list.get_item_metadata(sel[0]))
		Net.use.give_item(pl, id, int(count.value))
	var fill := func(q: String):
		list.clear()
		var ids := HazoItems.DEFS.keys()
		ids.sort_custom(func(a, b): return HazoItems.display_name(a) < HazoItems.display_name(b))
		for id in ids:
			var name := HazoItems.display_name(id)
			if not q.is_empty() and name.to_lower().find(q.to_lower()) < 0 \
					and str(id).find(q.to_lower()) < 0:
				continue
			var icon: Texture2D = null
			if HazoInventoryHud.current != null:
				icon = HazoInventoryHud.current.icons.icon(id)
			var i := list.add_item(name, icon)
			list.set_item_metadata(i, str(id))
	fill.call("")
	search.text_changed.connect(fill)
	_refill = func(): fill.call(search.text)
	list.item_activated.connect(func(_i): give.call())
	var give_row := HBoxContainer.new()
	give_row.add_child(count)
	give_row.add_child(UiKit.button("Give", give, 120))
	box.add_child(give_row)
	box.add_child(UiKit.caption("Double-click an item to give it."))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_child(UiKit.button("Empty inventory", func():
		var pl := _player()
		if pl == null:
			return
		for c in [HazoInventory.Place.HOTBAR, HazoInventory.Place.BAG, HazoInventory.Place.GEAR]:
			for i in pl.inventory.slots(c).size():
				pl.inventory.take(c, i)
		pl.inventory.fit_to_gear()
		if Net.items != null:
			Net.items._push_inventory(pl), 190))
	grid.add_child(UiKit.button("Heal fully", func():
		var pl := _player()
		if pl != null and pl.vitals != null:
			pl.vitals.reset(false), 190))
	box.add_child(grid)
	return UiKit.scroll(box)

func _survival_tab() -> Control:
	var box := VBoxContainer.new()
	if not HazoDev.powers():
		box.add_child(UiKit.caption("Only in a game you host."))
		return box
	var grid := GridContainer.new()
	grid.columns = 2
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
			var pl := _player()
			if pl != null and pl.vitals != null:
				act.call(pl.vitals), 190))
	box.add_child(grid)
	return box

func _world_tab() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UiKit.caption("Saved to the biome resource; the world is rebuilt."))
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
	var sc := UiKit.scroll(inner)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(sc)
	box.add_child(UiKit.button("Apply and rebuild world", _apply))
	return box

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
	var on := func(k: StringName) -> bool: return bool(GameSettings.get_value(&"developer", k))
	lines.append("%d FPS" % Engine.get_frames_per_second())
	if on.call(&"stats_frame_time"):
		lines.append("%.1f ms" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0))
	if on.call(&"stats_draw_calls"):
		lines.append("draw %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if world != null and (on.call(&"stats_position") or on.call(&"stats_biome")):
		var p = world.get("player")
		if p != null and is_instance_valid(p) and p.is_inside_tree():
			var pos: Vector3 = p.global_position
			if on.call(&"stats_position"):
				lines.append("pos %.0f %.0f %.0f" % [pos.x, pos.y, pos.z])
			var b = world.get("biomes")
			if b != null and on.call(&"stats_biome"):
				lines.append("biome %s" % biome_line(b, pos))
	if on.call(&"stats_view"):
		lines.append("view %d m" % GameSettings.view_distance)
	_stats.text = "\n".join(lines)
