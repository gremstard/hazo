class_name HazoCodex
extends Node

static var path := "user://codex.cfg"
static var recording := false
const SAVE_EVERY := 30.0
const LOG_MAX := 400

static var _cfg: ConfigFile

var world: Node
var _save_t := 0.0
var _last_pos := Vector3.INF
var _was_dead := false
var _was_swimming := false

static func _data() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(path)
	return _cfg

static func save() -> void:
	if recording:
		_data().save(path)

static func stat(key: String) -> float:
	return float(_data().get_value("stats", key, 0.0))

static func add(key: String, amount: float) -> void:
	_data().set_value("stats", key, stat(key) + amount)

static func at_least(key: String, value: float) -> void:
	if value > stat(key):
		_data().set_value("stats", key, value)

static func stat_keys() -> PackedStringArray:
	return _data().get_section_keys("stats") if _data().has_section("stats") else PackedStringArray()

static func first(key: String, text: String) -> void:
	var c := _data()
	if c.get_value("firsts", key, false):
		return
	c.set_value("firsts", key, true)
	var log: Array = c.get_value("log", "entries", [])
	log.push_front([int(Time.get_unix_time_from_system()), text])
	if log.size() > LOG_MAX:
		log.resize(LOG_MAX)
	c.set_value("log", "entries", log)

static func logbook() -> Array:
	return _data().get_value("log", "entries", [])

func _ready() -> void:
	if not recording:
		set_process(false)
		return
	Net.picked_up.connect(_on_picked)
	Net.craft_finished.connect(_on_crafted)

func _exit_tree() -> void:
	save()

func _on_picked(id: StringName, n: int) -> void:
	add("items_gained", n)
	first("item:" + str(id), "First " + HazoItems.display_name(id))

func _on_crafted(id: String, made: int) -> void:
	if made <= 0:
		return
	add("crafted", made)
	var out := str(HazoCrafting.recipe(id).get("out", id))
	first("craft:" + id, "Crafted " + HazoItems.display_name(StringName(out)))

func _process(delta: float) -> void:
	var p := world.get("player") as HazoPlayer if world != null else null
	if p == null:
		return
	add("play_seconds", delta)
	var dead := p.is_dead()
	if dead and not _was_dead:
		add("deaths", 1)
		var cause := p.net_death_cause if p.net_death_cause != "" else "unknown"
		add("death:" + cause, 1)
		first("death:" + cause, HazoVitalsHud.death_text(cause, 0))
	_was_dead = dead
	var pos := p.global_position
	var swimming := p.state == HazoPlayer.State.SWIMMING
	if swimming and not _was_swimming:
		first("swim", "First swim")
	_was_swimming = swimming
	if not dead and _last_pos != Vector3.INF:
		var step := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
		if step < 2.0:
			add("swum_m" if swimming else "walked_m", step)
	if swimming:
		at_least("deepest_m", p.sea_level() - p.eye_position().y)
	_last_pos = pos
	_save_t += delta
	if _save_t >= SAVE_EVERY:
		_save_t = 0.0
		save()
