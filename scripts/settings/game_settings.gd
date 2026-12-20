extends Node

const PATH := "user://settings.cfg"
var path := PATH

const SCHEMA := {
	"video": {
		"view_distance": {
			"label": "View distance", "type": "int", "default": 384,
			"min": 128, "max": 1536, "step": 32, "suffix": " m",
			"hint": "The main frame-rate dial. Terrain cost rises steeply with it.",
		},
		"fog_start_ratio": {
			"label": "Fog start", "type": "float", "default": 0.45,
			"min": 0.2, "max": 1.0, "step": 0.05,
			"hint": "Where haze begins, as a fraction of view distance. Lower hides a short view distance better.",
		},
		"shadows_enabled": {"label": "Shadows", "type": "bool", "default": true},
		"shadow_distance": {
			"label": "Shadow distance", "type": "float", "default": 420.0,
			"min": 20.0, "max": 800.0, "step": 10.0, "suffix": " m",
		},
		"msaa": {
			"label": "Anti-aliasing", "type": "enum", "default": 1,
			"options": ["Off", "2x", "4x", "8x"],
		},
		"vegetation_density": {
			"label": "Vegetation density", "type": "float", "default": 1.0,
			"min": 0.25, "max": 3.0, "step": 0.05,
			"hint": "Multiplies how much grass, reeds and props are placed. Raise it if the ground looks bald between patches; lower it for performance.",
		},
		"grass_distance": {
			"label": "Grass distance", "type": "float", "default": 1.0,
			"min": 0.5, "max": 2.2, "step": 0.1, "suffix": "x",
		},
		"vsync": {"label": "V-Sync", "type": "bool", "default": true},
		"window": {
			"label": "Window", "type": "enum", "default": 1,
			"options": ["Windowed", "Fullscreen windowed", "Fullscreen"],
		},
	},
	"controls": {
		"mouse_sensitivity": {
			"label": "Mouse sensitivity", "type": "float", "default": 0.6,
			"min": 0.05, "max": 3.0, "step": 0.05,
		},
		"invert_y": {"label": "Invert vertical look", "type": "bool", "default": false},
		"movement_tfps": {
			"label": "Head movement", "type": "float", "default": 1.0,
			"min": 0.0, "max": 1.0, "step": 0.05,
			"hint": "How much the camera follows the head bone's position. 0 removes head bob entirely.",
		},
		"rotation_tfps": {
			"label": "Head rotation", "type": "float", "default": 1.0,
			"min": 0.0, "max": 1.0, "step": 0.05,
			"hint": "How much the camera follows the head bone's rotation. Lower this first for motion sickness.",
		},
	},
	"audio": {
		"master_volume": {
			"label": "Master volume", "type": "float", "default": 0.8,
			"min": 0.0, "max": 1.0, "step": 0.05,
		},
		"music_volume": {
			"label": "Music volume", "type": "float", "default": 0.6,
			"min": 0.0, "max": 1.0, "step": 0.05,
			"hint": "The menu theme, and the odd quiet track out in the world.",
		},
		"voice_chat": {
			"label": "Voice chat", "type": "enum", "default": 0,
			"options": ["Push to talk", "Open mic", "Off"],
			"hint": "Players within 45 m hear you, louder the closer they are. Push to talk is B (Controls).",
		},
		"voice_volume": {
			"label": "Voice volume", "type": "float", "default": 0.9,
			"min": 0.0, "max": 1.0, "step": 0.05,
		},
	},
	"multiplayer": {
		"player_name": {
			"label": "Player name", "type": "string", "default": "Player",
			"max_length": 16,
			"hint": "What other players see above your head and in chat.",
		},
	},
	"developer": {
		"stats_frame_time": {"label": "Frame time", "type": "bool", "default": false},
		"stats_draw_calls": {"label": "Draw calls", "type": "bool", "default": false},
		"stats_position": {"label": "Position", "type": "bool", "default": false},
		"stats_biome": {"label": "Biome", "type": "bool", "default": false},
		"stats_view": {"label": "View distance", "type": "bool", "default": false},
	},
}
const INT_MIN := -2147483648
const INT_MAX := 2147483647
const MSAA_MODES := [
	Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X,
]

signal changed(section: StringName, key: StringName, value: Variant)
signal applied

var _values := {}

func _init() -> void:
	_reset_to_defaults()

func _ready() -> void:
	DisplayServer.window_set_title(str(ProjectSettings.get_setting("application/config/name", "HAZO")))
	get_tree().root.theme = UiKit.theme()
	HazoKeys.apply()
	ThemeDB.get_default_theme().default_font = UiKit.font()
	ThemeDB.fallback_font = UiKit.font()
	load_settings()
	apply_all()

func _reset_to_defaults() -> void:
	_values.clear()
	for section in SCHEMA:
		_values[section] = {}
		for key in SCHEMA[section]:
			_values[section][key] = _default(section, key)

func reset_section(section: StringName) -> void:
	if not SCHEMA.has(section):
		return
	for key in SCHEMA[section]:
		set_value(section, key, _default(section, key))

func _default(section: StringName, key: StringName) -> Variant:
	if section == &"video" and key == &"window" and launched():
		return 2
	return SCHEMA[section][key]["default"]

static func launched() -> bool:
	return not OS.get_environment("HAZO_ACCOUNT_ID").is_empty() or HazoOffline.on()

static func _window_key() -> String:
	return "window" if launched() else "window_dev"

func get_value(section: StringName, key: StringName) -> Variant:
	if _values.has(section) and _values[section].has(key):
		return _values[section][key]
	push_error("GameSettings: unknown setting %s/%s" % [section, key])
	return null

func set_value(section: StringName, key: StringName, value: Variant, save_now := true) -> void:
	if not _values.has(section) or not _values[section].has(key):
		push_error("GameSettings: unknown setting %s/%s" % [section, key])
		return
	var spec: Dictionary = SCHEMA[section][key]
	value = _coerce(spec, value)
	if _values[section][key] == value:
		return
	_values[section][key] = value
	changed.emit(section, key, value)
	_apply_one(section, key, value)
	if save_now:
		save_settings()

func _coerce(spec: Dictionary, value: Variant) -> Variant:
	match spec["type"]:
		"int":
			return clampi(int(value), int(spec.get("min", INT_MIN)), int(spec.get("max", INT_MAX)))
		"float":
			return clampf(float(value), float(spec.get("min", -1e30)), float(spec.get("max", 1e30)))
		"bool":
			return bool(value)
		"enum":
			return clampi(int(value), 0, (spec["options"] as Array).size() - 1)
		"string":
			var s := str(value).strip_edges()
			s = s.substr(0, int(spec.get("max_length", 32)))
			return s if not s.is_empty() else str(spec["default"])
	return value

var view_distance: int:
	get: return get_value(&"video", &"view_distance")
var fog_start_ratio: float:
	get: return get_value(&"video", &"fog_start_ratio")
var vegetation_density: float:
	get: return get_value(&"video", &"vegetation_density")
var shadows_enabled: bool:
	get: return get_value(&"video", &"shadows_enabled")
var shadow_distance: float:
	get: return get_value(&"video", &"shadow_distance")
var mouse_sensitivity: float:
	get: return get_value(&"controls", &"mouse_sensitivity")
var invert_y: bool:
	get: return get_value(&"controls", &"invert_y")
var movement_tfps: float:
	get: return get_value(&"controls", &"movement_tfps")
var rotation_tfps: float:
	get: return get_value(&"controls", &"rotation_tfps")
var player_name: String:
	get:
		var account := OS.get_environment("HAZO_ACCOUNT_NAME").strip_edges()
		if not account.is_empty():
			return account.left(24)
		return get_value(&"multiplayer", &"player_name")
var grass_distance: float:
	get: return get_value(&"video", &"grass_distance")

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for section in _values:
		for key in _values[section]:
			var stored: String = _window_key() if section == &"video" and key == &"window" else str(key)
			cfg.set_value(section, stored, _values[section][key])
	if _other_window != null:
		cfg.set_value("video", "window_dev" if launched() else "window", _other_window)
	cfg.set_value("meta", "version", SETTINGS_VERSION)
	var err := cfg.save(path)
	if err != OK:
		push_warning("GameSettings: could not save (%d)" % err)

const SETTINGS_VERSION := 4
var _other_window: Variant = null

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for section in SCHEMA:
		for key in SCHEMA[section]:
			var stored: String = _window_key() if section == "video" and key == "window" else key
			if cfg.has_section_key(section, stored):
				_values[section][key] = _coerce(SCHEMA[section][key], cfg.get_value(section, stored))
	var other_key := "window_dev" if launched() else "window"
	_other_window = cfg.get_value("video", other_key) if cfg.has_section_key("video", other_key) else null
	var version: int = int(cfg.get_value("meta", "version", 0))
	if version < 1:
		_values[&"video"][&"fullscreen"] = true
	if version < 2 and is_equal_approx(float(_values[&"video"][&"shadow_distance"]), 110.0):
		_values[&"video"][&"shadow_distance"] = 420.0
	if version < 3:
		var was_full := version < 1 or bool(cfg.get_value("video", "fullscreen", true))
		_values[&"video"][&"window"] = 1 if was_full else 0
	if version < 4:
		var old: int = int(_values[&"video"][&"window"]) if version < 3 \
				else int(cfg.get_value("video", "window", 1))
		var real := 0 if old == 0 else 2
		_values[&"video"][&"window"] = real if launched() else old
		_other_window = old if launched() else real
	if version < SETTINGS_VERSION:
		save_settings()

func _apply_window(mode: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if mode == 2:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var borderless := mode == 1
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, borderless)
	if borderless:
		var screen := DisplayServer.window_get_current_screen()
		DisplayServer.window_set_position(DisplayServer.screen_get_position(screen))
		DisplayServer.window_set_size(DisplayServer.screen_get_size(screen))

func apply_all() -> void:
	for section in _values:
		for key in _values[section]:
			_apply_one(section, key, _values[section][key])
	applied.emit()

func _apply_one(section: StringName, key: StringName, value: Variant) -> void:
	if section == &"audio":
		if key == &"voice_chat":
			return
		var name: StringName = {&"master_volume": &"Master", &"voice_volume": &"Voice"}.get(key, HazoMusic.BUS)
		var bus := AudioServer.get_bus_index(name)
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(value), 0.0001)))
			AudioServer.set_bus_mute(bus, float(value) <= 0.001)
		return
	if section != &"video":
		return
	match key:
		&"vsync":
			DisplayServer.window_set_vsync_mode(
					DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
		&"window":
			var forced_windowed: bool = "--windowed" in OS.get_cmdline_args() \
					or "-w" in OS.get_cmdline_args()
			_apply_window(0 if forced_windowed else int(value))
		&"msaa":
			var vp := get_viewport()
			if vp != null:
				vp.msaa_3d = MSAA_MODES[clampi(int(value), 0, MSAA_MODES.size() - 1)]
