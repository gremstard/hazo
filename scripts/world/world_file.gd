class_name HazoWorldFile
extends RefCounted

const DIR := "user://worlds"
const EXT := "hazoworld"
const FORMAT := 1

enum MapType { FROM_SEED = -1, NATURAL, ARCHIPELAGO, FULL_WORLD, ISLAND, ATOLL,
		ISTHMUS, PENINSULA, DELTA, RANDOM }
const MAP_TYPE_NAMES := {
	MapType.NATURAL: "Natural", MapType.ARCHIPELAGO: "Archipelago",
	MapType.FULL_WORLD: "Full world", MapType.ISLAND: "Island",
	MapType.ATOLL: "Atoll", MapType.ISTHMUS: "Isthmus",
	MapType.PENINSULA: "Peninsula", MapType.DELTA: "Delta",
	MapType.RANDOM: "Random",
}
const MAP_TYPE_COUNT := 9

const DAY_LENGTHS := [30, 60, 90, 120]
const DEFAULT_DAY_LENGTH := 60
const SHARED_CYCLE_MINUTES := 60

static var current: HazoWorldFile

var name := "World"
var seed_text := ""
var map_type: int = MapType.FROM_SEED
var game_type: int = HazoGameType.Type.LOCAL
var day_minutes: int = DEFAULT_DAY_LENGTH
var map_detail := 1
var fall_damage := true
var created := 0
var last_played := 0
var time_of_day := 0.3
var flat := false
var mod_world := ""
var path := ""
var state: Variant = {}

const BIOME_MAP_SIZES := [256, 512, 1024]
const MAP_DETAIL_NAMES := ["Low", "Normal", "High"]

static func numeric_seed(text: String) -> int:
	var t := text.strip_edges()
	if t.is_valid_int() and not t.begins_with("-") and t.length() <= 10:
		var v := t.to_int()
		if v >= 0 and v <= 0x7fffffff:
			return v
	return _hash_u31(t, 0)

static func _hash_u31(text: String, salt: int) -> int:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(("%d:" % salt + text).to_utf8_buffer())
	var d := ctx.finish()
	return ((d[0] << 24) | (d[1] << 16) | (d[2] << 8) | d[3]) & 0x7fffffff

static func seed_map_type(text: String) -> int:
	return _hash_u31(text.strip_edges(), 1) % MAP_TYPE_COUNT

static func random_seed_text() -> String:
	const A := ["ash", "grey", "salt", "rust", "dry", "cold", "red", "still",
			"low", "far", "wire", "burnt", "drowned", "quiet", "black", "pale"]
	const B := ["coast", "marsh", "ridge", "dunes", "hollow", "bay", "fen",
			"shelf", "reach", "flats", "sound", "point", "spit", "basin", "moor"]
	var r := RandomNumberGenerator.new()
	r.randomize()
	return "%s %s %d" % [A[r.randi() % A.size()], B[r.randi() % B.size()], r.randi_range(1, 999)]

func numeric() -> int:
	return numeric_seed(seed_text)

func resolved_map_type() -> int:
	return seed_map_type(seed_text) if map_type == MapType.FROM_SEED else map_type

func biome_map_size() -> int:
	return BIOME_MAP_SIZES[clampi(map_detail, 0, BIOME_MAP_SIZES.size() - 1)]

func uses_shared_clock() -> bool:
	return game_type != HazoGameType.Type.LOCAL

func to_dict() -> Dictionary:
	return {"format": FORMAT, "name": name, "seed": seed_text, "map_type": map_type,
			"game_type": game_type, "day_minutes": day_minutes, "map_detail": map_detail,
			"fall_damage": fall_damage, "created": created, "last_played": last_played, "time_of_day": time_of_day,
			"game_version": HazoVersion.current(), "flat": flat, "mod_world": mod_world,
			"state": state}

static func from_dict(d: Dictionary) -> HazoWorldFile:
	var w := HazoWorldFile.new()
	w.name = str(d.get("name", "World"))
	w.seed_text = str(d.get("seed", ""))
	w.map_type = clampi(int(d.get("map_type", MapType.FROM_SEED)), -1, MAP_TYPE_COUNT - 1)
	w.game_type = clampi(int(d.get("game_type", HazoGameType.Type.LOCAL)), 1, 3)
	w.day_minutes = int(d.get("day_minutes", DEFAULT_DAY_LENGTH))
	w.map_detail = clampi(int(d.get("map_detail", 1)), 0, BIOME_MAP_SIZES.size() - 1)
	w.fall_damage = bool(d.get("fall_damage", true))
	w.created = int(d.get("created", 0))
	w.last_played = int(d.get("last_played", 0))
	w.time_of_day = clampf(float(d.get("time_of_day", 0.3)), 0.0, 1.0)
	w.flat = bool(d.get("flat", false))
	w.mod_world = str(d.get("mod_world", ""))
	w.state = d.get("state", {})
	return w

func save() -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	if path.is_empty():
		path = _free_path(name)
	if created == 0:
		created = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t"))
	return OK

static func load_file(p: String) -> HazoWorldFile:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return null
	var w := from_dict(d)
	w.path = p
	return w

static func list() -> Array[HazoWorldFile]:
	var out: Array[HazoWorldFile] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	for fname in dir.get_files():
		if fname.get_extension() == EXT:
			var w := load_file(DIR.path_join(fname))
			if w != null:
				out.append(w)
	out.sort_custom(func(a, b): return maxi(a.last_played, a.created) > maxi(b.last_played, b.created))
	return out

func delete() -> void:
	if path.is_empty():
		return
	var abs_path := ProjectSettings.globalize_path(path)
	if OS.move_to_trash(abs_path) != OK:
		DirAccess.remove_absolute(abs_path)

static func _free_path(world_name: String) -> String:
	var slug := ""
	for c in world_name.to_lower():
		slug += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "-"
	while slug.contains("--"):
		slug = slug.replace("--", "-")
	slug = slug.trim_prefix("-").trim_suffix("-")
	if slug.is_empty():
		slug = "world"
	var p := DIR.path_join("%s.%s" % [slug, EXT])
	var n := 2
	while FileAccess.file_exists(p):
		p = DIR.path_join("%s-%d.%s" % [slug, n, EXT])
		n += 1
	return p

static func dev_default() -> HazoWorldFile:
	var w := HazoWorldFile.new()
	w.name = "Dev"
	w.seed_text = "424242"
	w.map_type = MapType.NATURAL
	return w

static func active() -> HazoWorldFile:
	if current == null:
		current = dev_default()
	return current
