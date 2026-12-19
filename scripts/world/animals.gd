class_name HazoAnimals
extends Node3D

enum Kind { PASSIVE, NEUTRAL, AGGRESSIVE, HUNTER, NEUTRAL_PASSIVE }

const GRASS := HazoBiomes.Biome.GRASSLAND
const COAST := HazoBiomes.Biome.COASTAL
const DESERT := HazoBiomes.Biome.DESERT
const MOUNT := HazoBiomes.Biome.MOUNTAINS

const SPECIES := {
	&"deer": {"model": "deer", "kind": Kind.PASSIVE, "biomes": {GRASS: 1.0, MOUNT: 0.8},
			"group": [1, 3], "size": 1.55, "hp": 50.0, "walk": 1.3, "run": 8.5, "sight": 22.0,
			"drops": {&"animal_hide": 3, &"animal_bones": 3}},
	&"fox": {"model": "fox", "kind": Kind.PASSIVE, "biomes": {GRASS: 0.5, MOUNT: 0.4, DESERT: 0.6},
			"group": [1, 1], "size": 0.62, "hp": 25.0, "walk": 1.2, "run": 7.5, "sight": 14.0,
			"drops": {&"fur": 2, &"fur_coat": 1, &"animal_bones": 1}},
	&"stag": {"model": "stag", "kind": Kind.NEUTRAL, "biomes": {GRASS: 0.35, MOUNT: 0.9},
			"group": [1, 2], "size": 2.0, "hp": 90.0, "walk": 1.3, "run": 8.0, "sight": 18.0,
			"dmg": 16.0, "wound": "medium", "knock": 2.5, "reach": 1.4, "cd": 1.6,
			"attack": "Attack_Headbutt", "drops": {&"animal_hide": 4, &"animal_bones": 4}},
	&"horse": {"model": "horse", "kind": Kind.PASSIVE,
			"biomes": {GRASS: 0.3, COAST: 0.3, DESERT: 0.3, MOUNT: 0.3},
			"group": [1, 3], "size": 2.0, "hp": 110.0, "walk": 1.5, "run": 11.0, "sight": 20.0,
			"drops": {&"animal_hide": 6, &"animal_bones": 6}},
	&"husky": {"model": "husky", "kind": Kind.NEUTRAL,
			"biomes": {GRASS: 0.25, COAST: 0.25, DESERT: 0.25, MOUNT: 0.25},
			"group": [1, 2], "size": 0.8, "hp": 45.0, "walk": 1.3, "run": 8.0, "sight": 14.0,
			"dmg": 9.0, "wound": "cut", "knock": 0.6, "reach": 1.0, "cd": 1.2,
			"drops": {&"fur": 3, &"fur_coat": 1, &"animal_bones": 2, &"animal_jaw": 1}},
	&"wolf": {"model": "wolf", "kind": Kind.HUNTER, "biomes": {MOUNT: 0.9},
			"group": [2, 3], "size": 0.95, "hp": 55.0, "walk": 1.4, "run": 8.0, "sight": 18.0,
			"sense": 45.0, "dmg": 12.0, "wound": "cut", "knock": 0.8, "reach": 1.1, "cd": 1.3,
			"drops": {&"fur": 3, &"fur_coat": 1, &"animal_bones": 2, &"animal_jaw": 1}},
	&"alpaca": {"model": "alpaca", "kind": Kind.NEUTRAL, "biomes": {DESERT: 1.0},
			"group": [2, 4], "size": 1.8, "hp": 70.0, "walk": 1.1, "run": 6.5, "sight": 14.0,
			"dmg": 10.0, "wound": "none", "knock": 2.0, "reach": 1.2, "cd": 1.6,
			"attack": "Attack_Kick", "drops": {&"wool": 6, &"animal_hide": 3, &"animal_bones": 4}},
	&"bull": {"model": "bull", "kind": Kind.AGGRESSIVE, "biomes": {GRASS: 0.04},
			"group": [1, 1], "size": 1.6, "hp": 220.0, "walk": 1.2, "run": 9.0, "sight": 16.0,
			"dmg": 28.0, "wound": "medium", "knock": 5.0, "reach": 1.6, "cd": 2.0,
			"attack": "Attack_Headbutt",
			"drops": {&"raw_beef": 8, &"animal_hide": 7, &"animal_bones": 7}},
	&"cow": {"model": "cow", "kind": Kind.NEUTRAL_PASSIVE, "biomes": {GRASS: 0.5},
			"group": [2, 4], "size": 1.55, "hp": 160.0, "walk": 1.0, "run": 6.0, "sight": 12.0,
			"drops": {&"raw_beef": 6, &"animal_hide": 6, &"animal_bones": 6}},
	&"sheep": {"model": "sheep", "kind": Kind.NEUTRAL_PASSIVE, "biomes": {GRASS: 0.5, MOUNT: 0.4},
			"group": [3, 6], "size": 1.0, "hp": 45.0, "walk": 1.0, "run": 6.5, "sight": 12.0,
			"drops": {&"wool": 5, &"animal_hide": 2, &"animal_bones": 3}},
	&"robin": {"model": "robin", "kind": Kind.PASSIVE, "flies": true,
			"biomes": {GRASS: 0.6, COAST: 0.3, MOUNT: 0.25},
			"group": [1, 3], "size": 0.15, "hp": 4.0, "walk": 0.8, "run": 9.0, "sight": 9.0,
			"drops": {&"feathers": 3}},
	&"fish1": {"model": "fish1", "kind": Kind.PASSIVE, "sea": 1.0, "group": [3, 6],
			"size": 0.45, "hp": 8.0, "walk": 1.0, "run": 4.0, "sight": 6.0, "depth": 1.5,
			"drops": {&"scales": 2, &"fish_meat": 1}},
	&"fish2": {"model": "fish2", "kind": Kind.PASSIVE, "sea": 1.0, "group": [3, 6],
			"size": 0.5, "hp": 8.0, "walk": 1.0, "run": 4.0, "sight": 6.0, "depth": 1.5,
			"drops": {&"scales": 2, &"fish_meat": 1}},
	&"fish3": {"model": "fish3", "kind": Kind.PASSIVE, "sea": 1.0, "group": [3, 6],
			"size": 0.3, "hp": 6.0, "walk": 0.9, "run": 3.5, "sight": 5.0, "depth": 1.5,
			"drops": {&"scales": 1, &"fish_meat": 1}},
	&"manta_ray": {"model": "manta_ray", "kind": Kind.PASSIVE, "sea": 0.25, "group": [1, 1],
			"size": 3.0, "hp": 60.0, "walk": 1.2, "run": 4.5, "sight": 8.0, "depth": 4.0,
			"drops": {&"fish_meat": 4}},
	&"whale": {"model": "whale", "kind": Kind.PASSIVE, "sea": 0.05, "group": [1, 1],
			"size": 9.0, "hp": 600.0, "walk": 1.5, "run": 3.0, "sight": 10.0, "depth": 14.0,
			"drops": {&"whale_oil": 6, &"fish_meat": 12, &"animal_bones": 10}},
	&"dolphin": {"model": "dolphin", "kind": Kind.NEUTRAL_PASSIVE, "sea": 0.3, "group": [2, 4],
			"size": 2.4, "hp": 90.0, "walk": 2.5, "run": 9.0, "sight": 12.0, "depth": 5.0,
			"drops": {&"fish_meat": 5, &"animal_bones": 3}},
	&"shark": {"model": "shark", "kind": Kind.HUNTER, "sea": 0.12, "group": [1, 1],
			"size": 3.2, "hp": 140.0, "walk": 1.8, "run": 5.0, "sight": 14.0, "depth": 6.0,
			"sense": 35.0, "dmg": 25.0, "wound": "deep", "knock": 1.5, "reach": 1.8, "cd": 1.8,
			"drops": {&"shark_tooth": 3, &"fish_meat": 6}},
}

const TICK := 0.1
const LAND_PER_PLAYER := 9
const SEA_PER_PLAYER := 10
const SPAWN_MIN := 70.0
const SPAWN_MAX := 170.0
const NEAR := 200.0
const DESPAWN := 260.0
const CAP := 160
const SPAWN_EVERY := 1.5
const SEND := 300.0
const BODY_FOR := 120.0
const LAYER := 1 << 9

static var _info := {}

var biomes: HazoBiomes
var auto_spawn := true

var _next_id := 1
var _tick_t := 0.0
var _spawn_t := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	if biomes != null and biomes.flat:
		auto_spawn = false

func get_animal(id: int) -> HazoAnimal:
	return get_node_or_null("A%d" % id) as HazoAnimal

func animals() -> Array[HazoAnimal]:
	var out: Array[HazoAnimal] = []
	for c in get_children():
		if c is HazoAnimal:
			out.append(c as HazoAnimal)
	return out

static func is_server() -> bool:
	var mp := Engine.get_main_loop() as SceneTree
	return mp != null and mp.root.multiplayer.is_server()

static func info(species: StringName) -> Dictionary:
	if _info.has(species):
		return _info[species]
	var d: Dictionary = SPECIES[species]
	var scene := load("res://assets/animals/%s.glb" % d["model"]) as PackedScene
	var probe := scene.instantiate()
	var box := _bounds(probe, Transform3D.IDENTITY, AABB())
	var anims := {}
	var players := probe.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var ap := players[0] as AnimationPlayer
		var names := ap.get_animation_list()
		var want := {"idle": ["Idle", "A_Idle_01"], "walk": ["Walk", "A_Hop_01"],
				"run": ["Gallop", "Run", "A_Fly_01"], "eat": ["Eating", "A_PeckGround_01"],
				"attack": [str(d.get("attack", "Attack")), "Attack", "Attack_Headbutt"],
				"hit": ["Idle_HitReact1", "A_Flutter"], "dead": ["Death"], "swim": ["Swim"]}
		for role in want:
			for w in want[role]:
				for n in names:
					if n == w or (role == "swim" and str(n).contains("Swim")):
						anims[role] = n
						break
				if anims.has(role):
					break
	probe.free()
	var sea := d.has("sea")
	var sc := float(d["size"]) / maxf(box.size.z if sea else box.size.y, 0.001)
	var turned := AABB(Vector3(-box.end.x, box.position.y, -box.end.z), box.size)
	var out := {"scene": scene, "scale": sc,
			"box": AABB(turned.position * sc, turned.size * sc), "anims": anims}
	_info[species] = out
	return out

static func _bounds(n: Node, xf: Transform3D, acc: AABB) -> AABB:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var a: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
		acc = a if acc.size == Vector3.ZERO else acc.merge(a)
	for c in n.get_children():
		acc = _bounds(c, t, acc)
	return acc

func spawn(species: StringName, at: Vector3, yaw := 0.0) -> HazoAnimal:
	var a := HazoAnimal.new()
	a.id = _next_id
	_next_id += 1
	a.name = "A%d" % a.id
	a.species = species
	a.manager = self
	a.pos = at
	a.yaw = yaw
	a.home = at
	add_child(a)
	a.global_position = at
	return a

func _players() -> Array[HazoPlayer]:
	var out: Array[HazoPlayer] = []
	if Session.players == null:
		return out
	for n in Session.players.get_children():
		var p := n as HazoPlayer
		if p != null:
			out.append(p)
	return out

func _populate() -> void:
	var players := _players()
	var all := animals()
	for a in all:
		var near := false
		for p in players:
			if a.pos.distance_to(p.global_position) < DESPAWN:
				near = true
				break
		if not near or (a.dead and (a.dead_for > BODY_FOR or a.stripped())):
			a.queue_free()
	if not auto_spawn or biomes == null or all.size() >= CAP:
		return
	for p in players:
		if p.is_dead():
			continue
		var land := 0
		var sea := 0
		for a in all:
			if a.dead or a.pos.distance_to(p.global_position) > NEAR:
				continue
			if a.is_sea():
				sea += 1
			else:
				land += 1
		var at := _spawn_point(p.global_position, players)
		if at == Vector3.INF:
			continue
		var wet := at.y < biomes.sea_level - 1.0
		if wet and sea < SEA_PER_PLAYER:
			_spawn_group(_pick_sea(at), at)
		elif not wet and land < LAND_PER_PLAYER:
			_spawn_group(_pick_land(at), at)

func _spawn_point(from: Vector3, players: Array[HazoPlayer]) -> Vector3:
	var ang := _rng.randf() * TAU
	var dist := _rng.randf_range(SPAWN_MIN, SPAWN_MAX)
	var x := from.x + sin(ang) * dist
	var z := from.z + cos(ang) * dist
	if not inside_map(x, z):
		return Vector3.INF
	for p in players:
		if Vector2(p.global_position.x - x, p.global_position.z - z).length() < SPAWN_MIN:
			return Vector3.INF
	return Vector3(x, biomes.height(x, z), z)

func inside_map(x: float, z: float) -> bool:
	var half := biomes.map_size * 0.5 - Vector2.ONE * 25.0
	return absf(x) < half.x and absf(z) < half.y

func _pick_land(at: Vector3) -> StringName:
	return pick_land(biomes.biome_at(at.x, at.z))

func pick_land(biome: int) -> StringName:
	var pool := {}
	for s in SPECIES:
		var b: Dictionary = SPECIES[s].get("biomes", {})
		if b.has(biome) and has_model(s):
			pool[s] = float(b[biome])
	return _weighted(pool)

func _pick_sea(at: Vector3) -> StringName:
	return pick_sea(biomes.sea_level - at.y)

static func has_model(species: StringName) -> bool:
	return ResourceLoader.exists("res://assets/animals/%s.glb" % SPECIES[species]["model"])

func pick_sea(depth: float) -> StringName:
	var pool := {}
	for s in SPECIES:
		var d: Dictionary = SPECIES[s]
		if d.has("sea") and depth >= float(d["depth"]) + 1.0:
			pool[s] = float(d["sea"])
	return _weighted(pool)

func _weighted(pool: Dictionary) -> StringName:
	var total := 0.0
	for s in pool:
		total += float(pool[s])
	var roll := _rng.randf() * maxf(total, 1.0)
	for s in pool:
		roll -= float(pool[s])
		if roll <= 0.0:
			return s
	return &""

func _spawn_group(species: StringName, at: Vector3) -> void:
	if species == &"":
		return
	var d: Dictionary = SPECIES[species]
	var g: Array = d["group"]
	var n := _rng.randi_range(int(g[0]), int(g[1]))
	var yaw := _rng.randf() * TAU
	for i in n:
		var p := at + Vector3(_rng.randf_range(-5, 5), 0, _rng.randf_range(-5, 5))
		if d.has("sea"):
			var floor_y := biomes.height(p.x, p.z)
			if biomes.sea_level - floor_y < float(d["depth"]):
				continue
			p.y = lerpf(floor_y + 1.0, biomes.sea_level - 1.0, _rng.randf())
		else:
			p.y = biomes.height(p.x, p.z)
			if p.y < biomes.sea_level + 0.4:
				continue
		spawn(species, p, yaw + _rng.randf_range(-0.6, 0.6))

func _physics_process(delta: float) -> void:
	if not is_server():
		return
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = SPAWN_EVERY
		_populate()
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	_tick_t += TICK
	var players := _players()
	for a in animals():
		if not a.is_queued_for_deletion():
			a.server_tick(TICK, players)
	_send(players)

func _send(players: Array[HazoPlayer]) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	var me := multiplayer.get_unique_id()
	var all := animals()
	var index := SPECIES.keys()
	for p in players:
		if p.owner_peer == me or p.owner_peer <= 0:
			continue
		var data := PackedFloat32Array()
		for a in all:
			if a.pos.distance_to(p.global_position) > SEND:
				continue
			data.append_array([float(a.id), float(index.find(a.species)), a.pos.x, a.pos.y,
					a.pos.z, a.yaw, float(a.anim), a.speed])
		_snap.rpc_id(p.owner_peer, data)

@rpc("authority", "call_remote", "unreliable_ordered")
func _snap(data: PackedFloat32Array) -> void:
	var index := SPECIES.keys()
	var now := Time.get_ticks_msec() / 1000.0
	for i in range(0, data.size() - 7, 8):
		var id := int(data[i])
		var a := get_animal(id)
		if a == null:
			var si := int(data[i + 1])
			if si < 0 or si >= index.size():
				continue
			a = HazoAnimal.new()
			a.id = id
			a.name = "A%d" % id
			a.species = index[si]
			a.manager = self
			a.pos = Vector3(data[i + 2], data[i + 3], data[i + 4])
			a.yaw = data[i + 5]
			add_child(a)
			a.global_position = a.pos
		a.pos = Vector3(data[i + 2], data[i + 3], data[i + 4])
		a.yaw = data[i + 5]
		a.set_anim(int(data[i + 6]))
		a.speed = data[i + 7]
		a.seen_at = now
	for a in animals():
		if now - a.seen_at > 1.0:
			a.queue_free()
