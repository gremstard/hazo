class_name HazoMusic
extends Node

const BUS := &"Music"
const PACK1 := "res://assets/NotJamMusicPack_ogg/"
const PACK2 := "res://assets/NotJamMusicPack2_ogg/"
const MENU := PACK1 + "Loopable_ogg/ChillMenu_Loopable.ogg"
const DIED := PACK2 + "Standalone/you_died.ogg"
const WORLD := {
	"land": [PACK2 + "Standalone/rainy_foothills.ogg", PACK2 + "Standalone/lazy_river_rally.ogg",
		PACK2 + "Standalone/safe_space.ogg"],
	"mountains": [PACK2 + "Standalone/peak_performance.ogg",
		PACK1 + "Standalone_ogg/KleptoLindaMountainA.ogg"],
	"caves": [PACK2 + "Standalone/crystal_caverns.ogg",
		PACK1 + "Standalone_ogg/KleptoLindaCavernsA.ogg"],
}
const QUIET_MIN := 240.0
const QUIET_MAX := 540.0
const FADE := 1.5

var _player: AudioStreamPlayer
var _fade: Tween
var _quiet := 0.0
var _rng := RandomNumberGenerator.new()

static func ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Master")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_bus()
	for key in [&"master_volume", &"music_volume"]:
		GameSettings._apply_one(&"audio", key, GameSettings.get_value(&"audio", key))
	_player = AudioStreamPlayer.new()
	_player.bus = BUS
	add_child(_player)
	_rng.randomize()
	_quiet = _rng.randf_range(QUIET_MIN * 0.5, QUIET_MAX * 0.5)

func play(path: String, loop: bool = false) -> void:
	if Net.dedicated or DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	if _player.playing and str(_player.get_meta(&"path", "")) == path:
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream = stream.duplicate()
		(stream as AudioStreamOggVorbis).loop = loop
	_cross_to(stream, path)

func stop() -> void:
	if _fade != null:
		_fade.kill()
	if not _player.playing:
		return
	_fade = create_tween()
	_fade.tween_property(_player, "volume_db", -40.0, FADE)
	_fade.tween_callback(_player.stop)

func playing() -> bool:
	return _player != null and _player.playing

func _cross_to(stream: AudioStream, path: String) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	if _player.playing:
		_fade.tween_property(_player, "volume_db", -40.0, FADE * 0.5)
	_fade.tween_callback(func():
		_player.stream = stream
		_player.set_meta(&"path", path)
		_player.volume_db = -40.0
		_player.play())
	_fade.tween_property(_player, "volume_db", 0.0, FADE)

func _process(delta: float) -> void:
	var w := HazoWorld.current
	if w == null or Net.dedicated:
		return
	if _player.playing:
		return
	_quiet -= delta
	if _quiet > 0.0:
		return
	_quiet = _rng.randf_range(QUIET_MIN, QUIET_MAX)
	var me := w.get("player") as HazoPlayer
	if me == null or me.is_dead():
		return
	var list: Array = WORLD[_where(w, me)]
	play(list[_rng.randi() % list.size()], false)

func _where(w: HazoWorld, me: HazoPlayer) -> String:
	if w.biomes == null:
		return "land"
	var at := me.global_position
	var hz: Vector2 = w.biomes.height_and_zone(at.x, at.z)
	if at.y < hz.x - 4.0:
		return "caves"
	if HazoSoil.family(int(hz.y)) == HazoBiomes.Biome.MOUNTAINS:
		return "mountains"
	return "land"
