class_name HazoMods
extends RefCounted

const DIR := "user://mods"
const MANIFEST := "mod.json"

static var mods: Array[Dictionary] = []
static var worlds: Array[Dictionary] = []
static var _loaded := false

static func load_all(dir := DIR) -> void:
	if _loaded:
		return
	_loaded = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var d := DirAccess.open(dir)
	if d == null:
		return
	var names := d.get_directories()
	names.sort()
	for n in names:
		_load_one(dir.path_join(n), n)

static func _load_one(path: String, id: String) -> void:
	var m := {"id": id, "name": id, "version": "", "description": "", "path": path,
			"main": null, "error": ""}
	mods.append(m)
	var f := FileAccess.open(path.path_join(MANIFEST), FileAccess.READ)
	if f == null:
		m["error"] = "no " + MANIFEST
		return
	var info = JSON.parse_string(f.get_as_text())
	if not (info is Dictionary):
		m["error"] = MANIFEST + " isn't JSON"
		return
	m["name"] = str(info.get("name", id))
	m["version"] = str(info.get("version", ""))
	m["description"] = str(info.get("description", ""))
	var main_path := path.path_join(str(info.get("main", "main.gd")))
	var script = load(main_path)
	if not (script is GDScript) or not (script as GDScript).can_instantiate():
		m["error"] = "its script doesn't load"
		push_warning("HazoMods: %s - %s" % [id, m["error"]])
		return
	var inst = (script as GDScript).new()
	m["main"] = inst
	if inst.has_method(&"init"):
		inst.call(&"init", m)
	print("HazoMods: loaded %s %s" % [m["name"], m["version"]])

static func add_item(id: StringName, def: Dictionary, description := "") -> void:
	HazoItems.DEFS[id] = def
	if not description.is_empty():
		HazoItems.DESC[id] = description

static func add_world(mod: Dictionary, key: String, name: String, description: String,
		make: Callable) -> void:
	worlds.append({"mod": mod["id"], "key": key, "name": name,
			"description": description, "make": make})

static func world_file(w: Dictionary) -> HazoWorldFile:
	var tag := "%s/%s" % [w["mod"], w["key"]]
	for f in HazoWorldFile.list():
		if f.mod_world == tag:
			return f
	var f: HazoWorldFile = (w["make"] as Callable).call()
	f.name = str(w["name"])
	f.mod_world = tag
	f.save()
	return f

static func world_ready(world: Node, file: HazoWorldFile) -> void:
	for m in mods:
		var inst = m["main"]
		if inst != null and inst.has_method(&"world_ready"):
			inst.call(&"world_ready", world, file)

static func folder() -> String:
	return ProjectSettings.globalize_path(DIR)
