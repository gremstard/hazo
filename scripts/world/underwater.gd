class_name HazoUnderwater
extends Node

const FOG_COLOR := Color(0.06, 0.30, 0.38)
const FOG_DENSITY := 0.09
const TINT := Color(0.04, 0.26, 0.34, 0.28)

var world: HazoWorld
var _under := false
var _saved := {}
var _tint: ColorRect

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_tint = ColorRect.new()
	_tint.color = TINT
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.visible = false
	layer.add_child(_tint)

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or world == null or world.biomes == null:
		return
	var c := cam.global_position
	var under := c.y < world.biomes.sea_level + HazoPlayer.WATER_LINE \
			and world.biomes.in_sea(c)
	if under != _under:
		_under = under
		_switch(under)

func _switch(under: bool) -> void:
	_tint.visible = under
	var env := world._environment()
	if env == null:
		return
	if under:
		_saved = {"mode": env.fog_mode, "density": env.fog_density,
				"color": env.fog_light_color, "energy": env.fog_light_energy,
				"sky": env.fog_sky_affect, "sun": env.fog_sun_scatter}
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = FOG_DENSITY
		env.fog_light_color = FOG_COLOR
		env.fog_light_energy = 1.0
		env.fog_sky_affect = 1.0
		env.fog_sun_scatter = 0.0
	elif not _saved.is_empty():
		env.fog_mode = _saved["mode"]
		env.fog_density = _saved["density"]
		env.fog_light_color = _saved["color"]
		env.fog_light_energy = _saved["energy"]
		env.fog_sky_affect = _saved["sky"]
		env.fog_sun_scatter = _saved["sun"]
