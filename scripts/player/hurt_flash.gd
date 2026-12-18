class_name HazoHurtFlash
extends Node

const FLASH := 1.0
const COLOR := Color(1.0, 0.08, 0.05)
const BODY_ALPHA := 0.55
const RIM_ALPHA := 0.5
const BLINK_ON := 0.18
const BLINK_EVERY := 0.5

var player: HazoPlayer
var _t := 0.0
var _blink := false
var _mat: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _on := false
var _rim: TextureRect

func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(COLOR, 0.0)
	_mat.render_priority = 1

func hit() -> void:
	_t = FLASH
	_blink = false

func drain() -> void:
	if _t > 0.0 and not _blink:
		return
	_t = FLASH
	_blink = true

func _process(delta: float) -> void:
	if _t <= 0.0:
		if _on:
			_tint(0.0)
		return
	_t = maxf(0.0, _t - delta)
	var k := _t / FLASH
	if _blink:
		var into := fmod(FLASH - _t, BLINK_EVERY)
		k = 1.0 if into < BLINK_ON else 0.0
	_tint(k)

func _tint(k: float) -> void:
	var want := k > 0.001
	if want != _on:
		_on = want
		_meshes.clear()
		if player != null and player.character_root != null:
			_collect(player.character_root)
		for m in _meshes:
			m.material_overlay = _mat if want else null
	_mat.albedo_color = Color(COLOR, BODY_ALPHA * k)
	_show_rim(k)

func _collect(n: Node) -> void:
	if n is MeshInstance3D:
		_meshes.append(n)
	for c in n.get_children():
		_collect(c)

func _show_rim(k: float) -> void:
	var mine := player != null and player.is_local() and not player.is_third_person()
	if not mine or k <= 0.001:
		if _rim != null:
			_rim.visible = false
		return
	if _rim == null:
		var layer := CanvasLayer.new()
		layer.layer = 3
		add_child(layer)
		var g := Gradient.new()
		g.set_color(0, Color(COLOR, 0.0))
		g.set_color(1, Color(COLOR, 1.0))
		g.add_point(0.55, Color(COLOR, 0.0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 1.0)
		tex.width = 256
		tex.height = 256
		_rim = TextureRect.new()
		_rim.texture = tex
		_rim.stretch_mode = TextureRect.STRETCH_SCALE
		_rim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_rim.set_anchors_preset(Control.PRESET_FULL_RECT)
		_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_rim)
	_rim.visible = true
	_rim.modulate = Color(1, 1, 1, RIM_ALPHA * k)
