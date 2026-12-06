class_name HazoVitalsHud
extends CanvasLayer

const RED := Color(0.86, 0.09, 0.08)
const FOOD := Color(0.93, 0.56, 0.16)
const WATER := Color(0.24, 0.60, 0.96)
const AIR := Color(0.78, 0.90, 1.0)
const SHADOW := Color(0, 0, 0, 0.35)
const FADE_AFTER := 1.6
const DEATH_GREY_TIME := 1.4
const DEATH_UI_DELAY := 1.6
const FADE_RATE := 2.2
const SHOW_RATE := 8.0

var player: HazoPlayer

var _canvas: Control
var _death: Control
var _grey: ShaderMaterial
var _death_ui: Control
var _cause: Label
var _respawn: Button
var _bag_button: Button
var _dead_for := 0.0
var _was_dead := false
var _t := 0.0

var _hp := 1.0
var _food := 1.0
var _water := 1.0
var _stamina := 1.0
var _last := {}
var _still := {"hp": 99.0, "stamina": 99.0, "air": 99.0}
var _alpha := {"hp": 0.0, "stamina": 0.0, "air": 0.0}
var _air := 1.0
var _since_gain := 99.0
var _status_age := {}

func _ready() -> void:
	layer = 4
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)
	_build_death()

func _build_death() -> void:
	_death = Control.new()
	_death.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.visible = false
	add_child(_death)
	var grey := ColorRect.new()
	grey.set_anchors_preset(Control.PRESET_FULL_RECT)
	grey.mouse_filter = Control.MOUSE_FILTER_STOP
	_grey = ShaderMaterial.new()
	_grey.shader = preload("res://shaders/greyscale.gdshader")
	grey.material = _grey
	_death.add_child(grey)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.add_child(centre)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_child(box)
	_death_ui = box
	_cause = UiKit.title("", 28)
	_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cause.modulate = Color(1, 1, 1, 0.85)
	box.add_child(_cause)
	box.add_child(UiKit.spacer(6))
	_respawn = UiKit.button("Respawn", func():
		_respawn.disabled = true
		_bag_button.disabled = true
		Net.respawn())
	box.add_child(_respawn)
	_bag_button = UiKit.button("Sleeping Bag", func():
		_respawn.disabled = true
		_bag_button.disabled = true
		Net.respawn(true))
	box.add_child(_bag_button)
	box.add_child(UiKit.button("Quit", func():
		if HazoWorld.current != null:
			HazoWorld.current.save_now()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")))

func _process(delta: float) -> void:
	_t += delta
	if player == null or not is_instance_valid(player):
		_canvas.visible = false
		return
	var cfg := player.survival
	var dead := player.is_dead()
	if dead != _was_dead:
		_on_dead_changed(dead)
	_death.visible = dead
	_canvas.visible = not dead
	if dead:
		_dead_for += delta
		_grey.set_shader_parameter(&"amount", smoothstep(0.0, DEATH_GREY_TIME, _dead_for))
		var ui_a := clampf((_dead_for - DEATH_UI_DELAY) / 0.6, 0.0, 1.0)
		_death_ui.modulate.a = ui_a
		_death_ui.visible = ui_a > 0.0
		_cause.text = death_text(player.net_death_cause, _pick)
		_bag_button.visible = HazoBuilding.current != null and not HazoBuilding.current.bags_of(
				HazoWorldSave.player_name(multiplayer.get_unique_id())).is_empty()
		return

	var ease_k := 1.0 - exp(-10.0 * delta)
	var hp := player.net_health / cfg.max_health
	var st := player.net_stamina / cfg.max_stamina
	_track("hp", hp, delta)
	_track("stamina", st, delta)
	var air := player.net_air / maxf(cfg.max_air, 0.01)
	_track("air", air, delta)
	_air = lerpf(_air, air, 1.0 - exp(-10.0 * delta))
	if st > float(_last.get("stamina_prev", st)) + 0.00001:
		_since_gain = 0.0
	else:
		_since_gain += delta
	_last["stamina_prev"] = st
	_hp = lerpf(_hp, hp, ease_k)
	_stamina = lerpf(_stamina, st, ease_k)
	_food = lerpf(_food, player.net_food / 100.0, ease_k)
	_water = lerpf(_water, player.net_water / 100.0, ease_k)

	for bit in HazoVitals.SHOWN:
		if player.net_status & bit:
			_status_age[bit] = float(_status_age.get(bit, 0.0)) + delta
		else:
			_status_age.erase(bit)
	_canvas.queue_redraw()

func _track(key: String, value: float, delta: float) -> void:
	if absf(value - float(_last.get(key, -1.0))) > 0.00001:
		_still[key] = 0.0
	else:
		_still[key] = float(_still[key]) + delta
	_last[key] = value
	var hide := value >= 0.999 and float(_still[key]) > FADE_AFTER
	var target := 0.0 if hide else 1.0
	var rate := FADE_RATE if hide else SHOW_RATE
	_alpha[key] = move_toward(float(_alpha[key]), target, rate * delta)

func _on_dead_changed(dead: bool) -> void:
	_was_dead = dead
	if dead:
		Music.play(HazoMusic.DIED, false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_respawn.disabled = false
		_bag_button.disabled = false
		_dead_for = 0.0
		_grey.set_shader_parameter(&"amount", 0.0)
		_death_ui.visible = false
		_pick = randi()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_hp = 1.0
		_stamina = 1.0

const BORDER_LINES := ["You died of fartherness", "You went where you couldn't",
		"You went where you weren't allowed"]
var _pick := 0

static func death_text(cause: String, pick: int = 0) -> String:
	match cause:
		"fell": return "You fell"
		"crashed": return "You hit something too fast"
		"thirst": return "You died of thirst"
		"starved": return "You starved"
		"poison": return "Poisoned"
		"radiation": return "Radiation"
		"broken leg": return "A broken leg was too much"
		"bled out": return "You bled out"
		"crossed the border": return BORDER_LINES[posmod(pick, BORDER_LINES.size())]
		"drowned": return "You drowned"
		"": return ""
	return cause.capitalize()

func _draw_hud() -> void:
	var vs := _canvas.size
	var u := vs.y / 1080.0
	var thick := maxf(12.0, roundf(28.0 * u))
	_draw_needs(vs, u, thick)
	_draw_stamina(vs, u, thick)
	_draw_health(vs, u, thick)
	_draw_air(vs, u, thick)
	_draw_statuses(vs, u, thick)

func _draw_needs(vs: Vector2, _u: float, thick: float) -> void:
	var length := vs.y * 0.56
	_canvas.draw_rect(Rect2(0, 0, thick, length * clampf(_food, 0.0, 1.0)), FOOD)
	_canvas.draw_rect(Rect2(thick, 0, thick, length * clampf(_water, 0.0, 1.0)), WATER)

func _draw_stamina(vs: Vector2, u: float, thick: float) -> void:
	var a := float(_alpha["stamina"])
	if a <= 0.001:
		return
	var margin := roundf(16.0 * u)
	var left := margin + thick * 2.0
	var right := HazoInventoryHud.column_left(vs) - margin
	var cx := (left + right) * 0.5
	var y := margin
	var width := (right - left) * clampf(_stamina, 0.0, 1.0)
	if width < 1.5 * u:
		var flash := 0.5 + 0.5 * sin(_t * TAU * 2.2)
		var c := Color.BLACK.lerp(Color.WHITE, flash)
		var lw := maxf(2.0, roundf(3.0 * u))
		var lh := thick * 3.0
		_canvas.draw_rect(Rect2(cx - lw * 0.5, y + thick * 0.5 - lh * 0.5, lw, lh), Color(c, a))
		return
	var bright := 0.92
	if _since_gain < 0.4:
		bright = 0.62 + 0.38 * (0.5 + 0.5 * sin(_t * TAU * 0.8))
	var r := Rect2(cx - width * 0.5, y, width, thick)
	_canvas.draw_rect(Rect2(r.position + Vector2(0, maxf(1.0, u)), r.size), Color(SHADOW, SHADOW.a * a))
	_canvas.draw_rect(r, Color(1, 1, 1, bright * a))

func _draw_health(vs: Vector2, _u: float, thick: float) -> void:
	var a := float(_alpha["hp"])
	var f := clampf(_hp, 0.0, 1.0)
	if a <= 0.001 or f <= 0.0:
		return
	var color := RED
	if f < 0.25:
		color = RED.lerp(Color.BLACK, clampf((0.25 - f) / 0.24, 0.0, 1.0))
	var circle := vs.x * 0.01
	var w := maxf(vs.x * f, circle)
	var h := thick
	var k := clampf((0.04 - f) / 0.03, 0.0, 1.0)
	h = lerpf(thick, circle, k)
	w = lerpf(w, circle, k)
	var r := Rect2((vs.x - w) * 0.5, vs.y - h, w, h)
	color.a = a
	if k > 0.0:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(int(minf(w, h) * 0.5 * k))
		sb.anti_aliasing = true
		_canvas.draw_style_box(sb, r)
	else:
		_canvas.draw_rect(r, color)

func _draw_air(vs: Vector2, u: float, thick: float) -> void:
	var a := float(_alpha["air"])
	var f := clampf(_air, 0.0, 1.0)
	if a <= 0.001:
		return
	var y := vs.y - thick - roundf(4.0 * u) - thick
	if f < 0.005:
		var flash := 0.5 + 0.5 * sin(_t * TAU * 2.2)
		var lw := maxf(2.0, roundf(3.0 * u))
		_canvas.draw_rect(Rect2(vs.x * 0.5 - lw * 0.5, y - thick, lw, thick * 3.0),
				Color(AIR.lerp(Color.BLACK, flash), a))
		return
	var w := vs.x * f
	_canvas.draw_rect(Rect2((vs.x - w) * 0.5, y, w, thick), Color(AIR, a))

func _draw_statuses(vs: Vector2, u: float, thick: float) -> void:
	var s := roundf(46.0 * u)
	var gap := roundf(8.0 * u)
	var x := roundf(12.0 * u)
	var y := vs.y - thick - roundf(10.0 * u) - s
	y -= (thick + roundf(4.0 * u)) * float(_alpha["air"])
	for bit in HazoVitals.SHOWN:
		if not _status_age.has(bit):
			continue
		var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - float(_status_age[bit]) / 0.25)
		var size := s * pop
		var r := Rect2(x + (s - size) * 0.5, y + (s - size) * 0.5, size, size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.5)
		bg.set_corner_radius_all(int(size * 0.22))
		_canvas.draw_style_box(bg, r)
		_draw_icon(bit, r.grow(-size * 0.16))
		x += s + gap

func _draw_icon(bit: int, r: Rect2) -> void:
	var c := r.get_center()
	var e := r.size.x
	match bit:
		HazoVitals.Status.BROKEN_LEG:
			var bone := Color(0.95, 0.92, 0.84)
			var w := maxf(2.0, e * 0.16)
			var a1 := c + Vector2(-0.42, 0.42) * e
			var a2 := c + Vector2(-0.06, 0.02) * e
			var b1 := c + Vector2(0.06, -0.10) * e
			var b2 := c + Vector2(0.42, -0.42) * e
			_canvas.draw_line(a1, a2, bone, w, true)
			_canvas.draw_line(b1, b2, bone, w, true)
			for end in [a1, b2]:
				_canvas.draw_circle(end, w * 0.85, bone)
			_canvas.draw_line(a2, b1, Color(0.85, 0.2, 0.15), maxf(1.0, w * 0.4), true)
		HazoVitals.Status.BLEEDING:
			var red := Color(0.80, 0.06, 0.06)
			var rad := e * 0.25
			var bottom := c + Vector2(-e * 0.08, e * 0.12)
			_canvas.draw_circle(bottom, rad, red)
			_canvas.draw_colored_polygon(PackedVector2Array([
				bottom + Vector2(0, -e * 0.58), bottom + Vector2(-rad, 0), bottom + Vector2(rad, 0)]), red)
			_canvas.draw_circle(c + Vector2(e * 0.32, e * 0.34), e * 0.09, red)
		HazoVitals.Status.DEEP_CUT:
			var red := Color(0.86, 0.05, 0.05)
			var w := maxf(3.0, e * 0.17)
			_canvas.draw_line(c + Vector2(-0.4, -0.3) * e, c + Vector2(0.4, 0.1) * e, red, w, true)
			_canvas.draw_circle(c + Vector2(-0.12, 0.3) * e, e * 0.1, red)
			_canvas.draw_circle(c + Vector2(0.18, 0.38) * e, e * 0.08, red)
		HazoVitals.Status.EMBEDDED:
			var red := Color(0.80, 0.06, 0.06)
			_canvas.draw_circle(c + Vector2(0.08, 0.1) * e, e * 0.2, red)
			var wood := Color(0.78, 0.6, 0.38)
			var tip := c + Vector2(0.08, 0.1) * e
			var tail := c + Vector2(-0.42, -0.42) * e
			_canvas.draw_line(tail, tip, wood, maxf(2.0, e * 0.1), true)
			_canvas.draw_line(tail, tail + Vector2(0.16, -0.02) * e, Color(0.95, 0.95, 0.95), maxf(2.0, e * 0.08), true)
			_canvas.draw_line(tail, tail + Vector2(-0.02, 0.16) * e, Color(0.95, 0.95, 0.95), maxf(2.0, e * 0.08), true)
		HazoVitals.Status.POISON:
			var g := Color(0.48, 0.86, 0.30)
			var rad := e * 0.27
			var bottom := c + Vector2(0, e * 0.14)
			_canvas.draw_circle(bottom, rad, g)
			_canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -e * 0.46), bottom + Vector2(-rad, 0), bottom + Vector2(rad, 0)]), g)
		HazoVitals.Status.SEASICK:
			var g := Color(0.62, 0.86, 0.36)
			var w := maxf(2.0, e * 0.11)
			for row in 3:
				var pts := PackedVector2Array()
				var yy := c.y + (float(row) - 1.0) * e * 0.3
				for j in 13:
					var t := float(j) / 12.0
					pts.append(Vector2(c.x + (t - 0.5) * e * 0.9, yy + sin(t * TAU * 1.5) * e * 0.08))
				_canvas.draw_polyline(pts, g, w, true)
		HazoVitals.Status.DEHYDRATED:
			var b := Color(0.45, 0.70, 0.98)
			var rad := e * 0.25
			var bottom := c + Vector2(0, e * 0.14)
			var w := maxf(2.0, e * 0.09)
			var pts := PackedVector2Array([c + Vector2(0, -e * 0.46)])
			for j in 13:
				var a := -PI * 0.15 + (PI * 1.3) * float(j) / 12.0
				pts.append(bottom + Vector2(cos(a), sin(a)) * rad)
			pts.append(c + Vector2(0, -e * 0.46))
			_canvas.draw_polyline(pts, b, w, true)
			_canvas.draw_polyline(PackedVector2Array([c + Vector2(-e * 0.05, -e * 0.12),
					c + Vector2(e * 0.06, e * 0.02), c + Vector2(-e * 0.04, e * 0.16)]),
					Color(0.85, 0.55, 0.30), maxf(1.0, w * 0.7), true)
		HazoVitals.Status.RADIATION:
			var y := Color(0.98, 0.84, 0.18)
			var outer := e * 0.5
			var inner := e * 0.14
			for i in 3:
				var a0 := -PI * 0.5 + TAU * float(i) / 3.0 - PI / 6.0
				var pts := PackedVector2Array()
				for j in 9:
					var a := a0 + (PI / 3.0) * float(j) / 8.0
					pts.append(c + Vector2(cos(a), sin(a)) * outer)
				for j in 9:
					var a := a0 + (PI / 3.0) * float(8 - j) / 8.0
					pts.append(c + Vector2(cos(a), sin(a)) * inner * 1.5)
				_canvas.draw_colored_polygon(pts, y)
			_canvas.draw_circle(c, inner, y)
