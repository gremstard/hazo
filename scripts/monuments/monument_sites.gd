class_name HazoMonumentSites
extends Node3D

const FOLDER := "res://monuments/"
const PRELOAD := 520.0
const LOAD := 420.0
const UNLOAD := 480.0
const TICK := 0.5

var biomes: HazoBiomes
var _nodes := {}
var _loading := {}
var _tick := 0.0

static var _catalogue := {}
static var _catalogued := false

static func catalogue() -> Dictionary:
	if _catalogued:
		return _catalogue
	_catalogued = true
	var files := PackedStringArray()
	if DirAccess.dir_exists_absolute(FOLDER):
		for f in DirAccess.get_files_at(FOLDER):
			f = f.trim_suffix(".remap")
			if f.ends_with(".tscn") and not files.has(f):
				files.append(f)
	files.sort()
	for f in files:
		var path := FOLDER + f
		var ps := load(path) as PackedScene
		if ps == null:
			continue
		var entry := _read(ps.get_state())
		if not entry.is_empty():
			_catalogue[path] = entry
	return _catalogue

static func _read(st: SceneState) -> Dictionary:
	if st == null or st.get_node_count() == 0:
		return {}
	var root_script := _prop(st, 0, &"script") as Script
	if root_script == null or root_script.resource_path != "res://scripts/monuments/monument.gd":
		return {}
	var size := int(_prop(st, 0, &"size", HazoMonument.Size.LARGE))
	var loot: Array = []
	for i in range(1, st.get_node_count()):
		var s := _prop(st, i, &"script") as Script
		if s == null or s.resource_path != "res://scripts/monuments/marker.gd":
			continue
		if str(st.get_node_path(i, true)) != ".":
			continue
		if int(_prop(st, i, &"kind", HazoMonumentMarker.Kind.LOOT)) != HazoMonumentMarker.Kind.LOOT:
			continue
		var t: Transform3D = _prop(st, i, &"transform", Transform3D.IDENTITY)
		loot.append([t.origin, float(_prop(st, i, &"scatter", 0.0))])
	return {"tier": HazoMonument.tier_of(size), "loot": loot}

static func tiers() -> Dictionary:
	var out := {}
	var cat := catalogue()
	for path in cat:
		out[int(cat[path]["tier"])] = true
	return out

static func _prop(st: SceneState, node: int, prop: StringName, fallback: Variant = null) -> Variant:
	for k in st.get_node_property_count(node):
		if st.get_node_property_name(node, k) == prop:
			return st.get_node_property_value(node, k)
	return fallback

static func site_monument(b: HazoBiomes, si: int) -> Dictionary:
	if b == null or b.roads == null or si < 0 or si >= b.roads.sites.size():
		return {}
	var site: Dictionary = b.roads.sites[si]
	var tier := int(site["tier"])
	var choices: Array = []
	var cat := catalogue()
	for path in cat:
		if int(cat[path]["tier"]) == tier:
			choices.append(path)
	if choices.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([b.seed, "monument", si])
	var path: String = choices[rng.randi() % choices.size()]
	var xform := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), site["pos"])
	return {"path": path, "xform": xform}

static func loot_spots(b: HazoBiomes, si: int) -> Array:
	var m := site_monument(b, si)
	if m.is_empty():
		return []
	var xform: Transform3D = m["xform"]
	var out: Array = []
	for l in catalogue()[m["path"]]["loot"]:
		out.append([xform * (l[0] as Vector3), l[1]])
	return out

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or biomes == null or biomes.roads == null:
		return
	_tick = TICK
	var at := _viewers()
	for si in biomes.roads.sites.size():
		var near := _nearest(at, biomes.roads.sites[si]["pos"])
		if _nodes.has(si):
			if near > UNLOAD:
				(_nodes[si] as Node).queue_free()
				_nodes.erase(si)
			continue
		if near > PRELOAD:
			continue
		var m := site_monument(biomes, si)
		if m.is_empty():
			continue
		var path: String = m["path"]
		if not _loading.has(si):
			ResourceLoader.load_threaded_request(path)
			_loading[si] = path
		if near > LOAD:
			continue
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_loading.erase(si)
		var ps := ResourceLoader.load_threaded_get(path) as PackedScene \
				if status == ResourceLoader.THREAD_LOAD_LOADED else load(path) as PackedScene
		if ps == null:
			continue
		var n := ps.instantiate() as Node3D
		n.name = "Site%d" % si
		n.transform = m["xform"]
		add_child(n)
		_nodes[si] = n

func _viewers() -> PackedVector3Array:
	var out := PackedVector3Array()
	var players := get_parent().get("players") as Node3D if get_parent() != null else null
	if players != null:
		for p in players.get_children():
			if p is Node3D:
				out.append((p as Node3D).global_position)
	if out.is_empty():
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			out.append(cam.global_position)
	return out

static func _nearest(at: PackedVector3Array, p: Vector3) -> float:
	var best := INF
	for a in at:
		best = minf(best, Vector2(a.x - p.x, a.z - p.z).length())
	return best
