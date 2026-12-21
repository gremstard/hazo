class_name HazoWorld
extends Node3D

const PLAYER_SCENE := "res://scenes/player/player.tscn"

@export var biomes: HazoBiomes
@export var terrain: Node3D
var players: Node3D
var player: Node3D
@export var day_cycle: DayCycle
@export var water: MeshInstance3D
var water_reach_override: float = 0.0
@export var terrain_material: ShaderMaterial

@export_group("Spawn")
@export var spawn_hint: Vector2 = Vector2.ZERO
@export var spawn_timeout: float = 10.0
@export var spawn_protection: float = 8.0
@export var spawn_tolerance: float = 2.0
@export var spawn_clearance_radius: float = 24.0

@export_group("View distance")
@export var view_distance: int = 512:
	set(v):
		view_distance = v
		_apply_view_distance()
@export_range(0.2, 1.0) var fog_start_ratio: float = 0.45
@export var shadow_distance: float = 420.0

signal player_spawned(position: Vector3)

var _spawned := false
var _waited := 0.0
var _viewer: Node3D
var _spawn_xz: Vector2
var _ground_height: float
var _probe_up := 30.0

var saved_players := {}
var building_node: HazoBuilding
var worked_node: HazoWorked
var bodies_node: HazoBodies
var loot_node: HazoLoot
var animals: HazoAnimals
var _restored_ground := {}
const AUTOSAVE := 120.0
var _autosave_t := 0.0
var _cached_foot_offset: float = -1.0
var _veg_base_density: Dictionary = {}

static var current: HazoWorld

static func protected(at: Vector3) -> bool:
	if current == null or current.biomes == null or current.biomes.roads == null:
		return false
	return current.biomes.roads.protected_site(at.x, at.z) >= 0

func _ready() -> void:
	current = self
	players = Session.players
	HazoMods.load_all()
	Music.stop()
	if terrain == null or players == null or biomes == null:
		push_error("HazoWorld: biomes / terrain / players not wired.")
		set_physics_process(false)
		return

	if multiplayer.multiplayer_peer == null:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	var wf := HazoWorldFile.current
	if multiplayer.is_server() and wf != null and wf.state is Dictionary and not wf.state.is_empty():
		saved_players = HazoWorldSave.players_of(wf.state)
	if multiplayer.is_server():
		Net.peer_world_ready.connect(_spawn_player)
		multiplayer.peer_disconnected.connect(_despawn_player)

	_apply_settings()
	GameSettings.changed.connect(_on_setting_changed)
	_apply_view_distance()
	_sync_terrain_material()
	_place_water()

	if Net.dedicated:
		pass
	elif multiplayer.is_server():
		_spawn_player(multiplayer.get_unique_id())
	else:
		_announce_ready.call_deferred()
		_spawned = true
	_spawn_xz = _spawn_points.get(multiplayer.get_unique_id(), _find_land(spawn_hint))
	_ground_height = biomes.height(_spawn_xz.x, _spawn_xz.y)
	if _restored_ground.has(multiplayer.get_unique_id()):
		_ground_height = _restored_ground[multiplayer.get_unique_id()]
		_probe_up = 1.5
	if not Net.dedicated:
		_await_local_player()

	fence = HazoBorderFence.new()
	fence.name = "BorderFence"
	add_child(fence)
	fence.build(biomes)

	ground_items = HazoGroundItems.new()
	ground_items.name = "GroundItems"
	ground_items.biomes = biomes
	ground_items.terrain = terrain
	add_child(ground_items)
	var cracks := HazoCracks.new()
	cracks.name = "Cracks"
	add_child(cracks)
	var bodies := HazoBodies.new()
	bodies.name = "Bodies"
	add_child(bodies)
	bodies_node = bodies
	var loot := HazoLoot.new()
	loot.name = "Loot"
	loot.biomes = biomes
	add_child(loot)
	loot_node = loot
	var monuments := HazoMonumentSites.new()
	monuments.name = "Monuments"
	monuments.biomes = biomes
	add_child(monuments)
	animals = HazoAnimals.new()
	animals.name = "Animals"
	animals.biomes = biomes
	add_child(animals)
	var use := HazoUse.new()
	use.name = "Use"
	use.biomes = biomes
	use.instancer = terrain.get_node_or_null(^"Vegetation") as Node3D
	_outline_vegetation(use.instancer)
	add_child(use)
	var veins := HazoMetalVeins.new()
	veins.name = "Veins"
	veins.biomes = biomes
	add_child(veins)
	var building := HazoBuilding.new()
	building.name = "Building"
	add_child(building)
	building_node = building
	var worked := HazoWorked.new()
	worked.name = "Worked"
	worked.instancer = use.instancer
	worked.use = use
	add_child(worked)
	worked_node = worked
	Net.terrain_edits = []
	Net.alloys = HazoAlloyBook.new()
	Net.alloys.seed = biomes.seed
	HazoAlloys.world_seed = biomes.seed
	if multiplayer.is_server() and wf != null and wf.state is Dictionary and not wf.state.is_empty():
		HazoWorldSave.apply(self, wf.state)

	Chat.active = true
	Voice.active = true
	Net.register_terrain_editor(_apply_terrain_edit)
	Net.register_respawner(respawn)
	HazoMods.world_ready.call_deferred(self, HazoWorldFile.active())

var climate_image: Image
var _trample: HazoSnowTrample
var fence: HazoBorderFence
var ground_items: HazoGroundItems
var _ambience: HazoAmbience

const BORDER_GRACE := 0.5

func _check_borders() -> void:
	if Session.players == null:
		return
	var half := biomes.map_size * 0.5 + Vector2.ONE * BORDER_GRACE
	for p in Session.players.get_children():
		var n := p as Node3D
		if n == null or not n.is_inside_tree():
			continue
		var at := n.global_position
		if absf(at.x) > half.x or absf(at.z) > half.y:
			_kill(n, "crossed the border")

func _kill(n: Node3D, cause: String) -> void:
	if n.has_method("die"):
		n.call("die", cause)

func respawn(peer_id: int, at_bag: bool = false) -> void:
	var p := Session.get_player(peer_id)
	if p == null or not p.call("is_dead") or _held.has(peer_id):
		return
	var xz := _random_coast_spawn()
	var ground := biomes.height(xz.x, xz.y)
	var up := 30.0
	if at_bag and building_node != null:
		var bags := building_node.bags_of(HazoWorldSave.player_name(peer_id))
		if not bags.is_empty():
			var at: Vector3 = bags[0]["pos"]
			xz = Vector2(at.x, at.z)
			ground = at.y + 0.14
			up = 1.5
	p.global_position = Vector3(xz.x, _stand_height(ground, p), xz.y)
	p.call("teleported")
	_held[peer_id] = {"xz": xz, "ground": ground, "t": 0.0, "revive": true, "up": up}

func _setup_climate() -> void:
	if terrain_material == null:
		return
	climate_image = biomes.bake_climate_map(HazoWorldFile.active().biome_map_size())
	terrain_material.set_shader_parameter("climate_map",
			ImageTexture.create_from_image(climate_image))

	if terrain_material.get_shader_parameter("snow_noise") == null:
		var drift := FastNoiseLite.new()
		drift.seed = biomes.seed + 77
		drift.frequency = 0.02
		drift.fractal_octaves = 3
		var drift_tex := NoiseTexture2D.new()
		drift_tex.noise = drift
		drift_tex.seamless = true
		drift_tex.width = 256
		drift_tex.height = 256
		terrain_material.set_shader_parameter("snow_noise", drift_tex)

	if _trample == null:
		_trample = HazoSnowTrample.new()
		_trample.name = "SnowTrample"
		add_child(_trample)
	_trample.world = self
	_trample.snow_material = terrain_material
	_trample.climate = climate_image
	_trample.map_extent = biomes.map_extent()
	_trample._push_params()

	if _ambience == null:
		_ambience = HazoAmbience.new()
		_ambience.name = "Ambience"
		add_child(_ambience)
	_ambience.biomes = biomes
	if get_node_or_null("Underwater") == null:
		var uw := HazoUnderwater.new()
		uw.name = "Underwater"
		uw.world = self
		add_child(uw)
	if not Net.dedicated and get_node_or_null("Codex") == null:
		var codex := HazoCodex.new()
		codex.name = "Codex"
		codex.world = self
		add_child(codex)

func _apply_settings() -> void:
	view_distance = GameSettings.view_distance
	fog_start_ratio = GameSettings.fog_start_ratio
	shadow_distance = GameSettings.shadow_distance

	if not multiplayer.is_server():
		Net.apply_world_config(biomes)
	var world := HazoWorldFile.active()
	biomes.seed = world.numeric()
	biomes.map_type = world.resolved_map_type()
	if multiplayer.is_server():
		biomes.flat = world.flat
	_setup_clock(world)
	var img := biomes.bake_biome_map(world.biome_map_size())
	if terrain_material != null:
		terrain_material.set_shader_parameter("biome_map", ImageTexture.create_from_image(img))
		var roads_img := biomes.roads.bake_map(biomes.map_extent()) if biomes.roads != null else null
		terrain_material.set_shader_parameter("road_map",
				ImageTexture.create_from_image(roads_img) if roads_img != null else null)
		terrain_material.set_shader_parameter("floor_map", HazoMonumentFloor.floor_texture())
	var water_mat := water.material_override as ShaderMaterial if water != null else null
	if water_mat != null:
		water_mat.set_shader_parameter("land_map", ImageTexture.create_from_image(biomes.bake_land_map()))
		water_mat.set_shader_parameter("land_extent", biomes.map_extent())
		water_mat.set_shader_parameter("land_dry_above", HazoBiomes.DRY_ABOVE)
	_setup_climate()

	for light in find_children("*", "DirectionalLight3D", true, false):
		(light as DirectionalLight3D).shadow_enabled = GameSettings.shadows_enabled
	_apply_vegetation_density()
	_apply_grass_distance()

func _setup_clock(world: HazoWorldFile) -> void:
	if day_cycle == null:
		return
	day_cycle.shared_clock = world.uses_shared_clock()
	day_cycle.cycle_seconds = 60.0 * (HazoWorldFile.SHARED_CYCLE_MINUTES
			if world.uses_shared_clock() else world.day_minutes)
	if world.uses_shared_clock():
		day_cycle.phase = DayCycle.shared_phase(Time.get_unix_time_from_system(),
				day_cycle.cycle_seconds)
		day_cycle.time_of_day = day_cycle._phase_to_tod(day_cycle.phase)
	elif not multiplayer.is_server() and Net.world_config.has("phase"):
		day_cycle.phase = float(Net.world_config["phase"])
		day_cycle.time_of_day = day_cycle._phase_to_tod(day_cycle.phase)
	else:
		day_cycle.time_of_day = world.time_of_day

func _save_world_state() -> void:
	var world := HazoWorldFile.current
	if world == null or world.path.is_empty() or multiplayer.multiplayer_peer == null \
			or not multiplayer.is_server():
		return
	if day_cycle != null:
		world.time_of_day = day_cycle.time_of_day
	world.state = HazoWorldSave.collect(self)
	world.last_played = int(Time.get_unix_time_from_system())
	world.save()

func _apply_vegetation_density() -> void:
	if terrain == null:
		return
	var inst := terrain.get_node_or_null("Vegetation")
	if inst == null:
		return
	var lib = inst.get("library")
	if lib == null:
		return
	var mult: float = GameSettings.vegetation_density
	if biomes.flat:
		mult = 0.0
	for id in lib.call("get_all_item_ids"):
		var item = lib.call("get_item", id)
		if item == null:
			continue
		var gen = item.get("generator")
		if gen == null:
			continue
		if not _veg_base_density.has(id):
			_veg_base_density[id] = float(gen.get("density"))
		gen.set("density", _veg_base_density[id] * mult)

var _veg_base_ratio: Dictionary = {}

func _apply_grass_distance() -> void:
	var inst := terrain.get_node_or_null("Vegetation") if terrain != null else null
	var lib = inst.get("library") if inst != null else null
	if lib == null:
		return
	for id in lib.call("get_all_item_ids"):
		var item = lib.call("get_item", id)
		if item == null or not item.has_meta(&"ground_cover"):
			continue
		if not _veg_base_ratio.has(id):
			_veg_base_ratio[id] = item.get("_mesh_lod_distance_ratios")
		var ratios := PackedFloat32Array()
		for r in _veg_base_ratio[id]:
			ratios.append(minf(r * GameSettings.grass_distance, 1.0))
		item.set("_mesh_lod_distance_ratios", ratios)

func _on_setting_changed(section: StringName, key: StringName, value: Variant) -> void:
	if section != &"video":
		return
	match key:
		&"vegetation_density":
			_apply_vegetation_density()
		&"grass_distance":
			_apply_grass_distance()
		&"view_distance":
			view_distance = int(value)
		&"fog_start_ratio":
			fog_start_ratio = float(value)
			_apply_view_distance()
		&"shadow_distance":
			shadow_distance = float(value)
			_apply_view_distance()
		&"shadows_enabled":
			for light in find_children("*", "DirectionalLight3D", true, false):
				(light as DirectionalLight3D).shadow_enabled = bool(value)

func _announce_ready() -> void:
	for _i in 4:
		await get_tree().process_frame
	Net.notify_world_ready.rpc_id(1)

var _spawn_anchor := Vector2.INF
var _spawn_points := {}
var _spawn_rng := RandomNumberGenerator.new()

func spawn_point_for(peer_id: int) -> Vector2:
	if spawn_hint != Vector2.ZERO:
		return _find_land(spawn_hint)
	if biomes.flat:
		return Vector2.ZERO if peer_id == 1 else \
				Vector2(cos(float(peer_id % 628) * 0.01), sin(float(peer_id % 628) * 0.01)) * 3.0
	var rule: int = HazoGameType.rules(Net.game_type)["spawn"]
	if rule == HazoGameType.Spawn.RANDOM_COAST:
		return _random_coast_spawn()
	if _spawn_anchor == Vector2.INF:
		_spawn_anchor = _shared_random_spawn() \
				if rule == HazoGameType.Spawn.RANDOM_SHARED else _dedicated_spawn()
	if peer_id == 1:
		return _spawn_anchor
	var a: float = float(peer_id % 628) * 0.01
	var ring := _spawn_anchor + Vector2(cos(a), sin(a)) * 3.0
	return ring if is_safe_spawn(ring.x, ring.y) else _spawn_anchor

func _dedicated_spawn() -> Vector2:
	for i in 6000:
		var r: float = 12.0 * sqrt(float(i))
		var a: float = float(i) * 2.399963
		var p := Vector2(cos(a), sin(a)) * r
		if _is_shore(p) and is_safe_spawn(p.x, p.y):
			return p
	push_warning("HazoWorld: no safe shore found for the dedicated spawn.")
	return _find_land(Vector2.ZERO)

func _shared_random_spawn() -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(biomes.seed * 7919 + 1)
	return _random_shore(rng)

func _random_coast_spawn() -> Vector2:
	if _spawn_rng.seed == 0:
		_spawn_rng.randomize()
	return _random_shore(_spawn_rng)

func _random_shore(rng: RandomNumberGenerator) -> Vector2:
	var half := biomes.map_size * 0.5 - Vector2(40.0, 40.0)
	for i in 4000:
		var x := rng.randf_range(-half.x, half.x)
		var z := pow(rng.randf(), 2.2) * half.y * (1.0 if rng.randf() < 0.5 else -1.0)
		var p := Vector2(x, z)
		if _is_shore(p) and is_safe_spawn(p.x, p.y):
			return p
	return _dedicated_spawn()

func _is_shore(p: Vector2) -> bool:
	return int(biomes.height_and_zone(p.x, p.y).y) == HazoBiomes.Zone.COASTAL_SHORE

func is_safe_spawn(x: float, z: float) -> bool:
	var half := biomes.map_size * 0.5
	if absf(x) > half.x - 30.0 or absf(z) > half.y - 30.0:
		return false
	var hz := biomes.height_and_zone(x, z)
	var h: float = hz.x
	if h < biomes.sea_level + 0.4:
		return false
	for d in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
		if absf(biomes.height(x + d.x, z + d.y) - h) > 1.2:
			return false
	if biomes.caves_enabled:
		var profile := biomes.cave_profile(int(hz.y))
		if profile.x > 0.0:
			var entrance := biomes.has_entrance(x, z)
			for depth in [0.5, 1.5, 3.0]:
				if biomes.cave_sdf(x, h - depth, z, h, profile, entrance) > 0.0:
					return false
	return true

func _spawn_player(peer_id: int) -> void:
	var p := Session.spawn_player(peer_id)
	if p == null:
		return
	var xz := spawn_point_for(peer_id)
	var ground := biomes.height(xz.x, xz.y)
	var rec: Dictionary = saved_players.get(HazoWorldSave.player_name(peer_id), {})
	var restored := not rec.is_empty() and float(rec.get("health", 0.0)) > 0.0 and p is HazoPlayer
	if restored:
		var at: Vector3 = rec["pos"]
		xz = Vector2(at.x, at.z)
		ground = at.y - _foot_offset(p) - 0.05
		_restored_ground[peer_id] = ground
		HazoWorldSave.restore_player(p as HazoPlayer, rec)
	_spawn_points[peer_id] = xz
	p.global_position = Vector3(xz.x, _stand_height(ground, p), xz.y)
	if p is CharacterBody3D:
		(p as CharacterBody3D).velocity = Vector3.ZERO
	if p.has_method("protect"):
		p.call("protect", spawn_protection)
	if multiplayer.is_server():
		Net.alloys_send(peer_id)
	if peer_id != multiplayer.get_unique_id():
		_attach_server_viewer(p)
		Net.send_ground_state(peer_id)
		Net.send_building_state(peer_id)
		Net.send_worked_state(peer_id)
		Net.send_bodies_state(peer_id)
		Net.send_loot_state(peer_id)
		Net.send_terrain_state(peer_id)
		Net.send_veins_state(peer_id)
		_held[peer_id] = {"xz": xz, "ground": ground, "t": 0.0,
				"up": 1.5 if restored else 30.0}

func _despawn_player(peer_id: int) -> void:
	_held.erase(peer_id)
	var leaving := Session.get_player(peer_id) as HazoPlayer
	var who := HazoWorldSave.player_name(peer_id)
	if leaving != null and who != "":
		saved_players[who] = HazoWorldSave.player_record(leaving)
	Session.despawn_player(peer_id)

func _attach_server_viewer(p: Node3D) -> void:
	if not multiplayer.is_server() or not ClassDB.class_exists(&"VoxelViewer"):
		return
	if not p.find_children("*", "VoxelViewer", true, false).is_empty():
		return
	var v: Node3D = ClassDB.instantiate(&"VoxelViewer")
	v.name = "ServerViewer"
	v.set("view_distance", 96)
	v.set("requires_collisions", true)
	v.set("requires_visuals", false)
	p.add_child(v)

var _held := {}

func _hold_remote_players(delta: float) -> void:
	if _held.is_empty():
		return
	var space := get_world_3d().direct_space_state
	for peer_id in _held.keys():
		var p := Session.get_player(peer_id)
		if p == null:
			_held.erase(peer_id)
			continue
		var h: Dictionary = _held[peer_id]
		h["t"] = float(h["t"]) + delta
		var xz: Vector2 = h["xz"]
		var q := PhysicsRayQueryParameters3D.create(
				Vector3(xz.x, float(h["ground"]) + float(h.get("up", 30.0)), xz.y),
				Vector3(xz.x, float(h["ground"]) - 30.0, xz.y))
		if p is CollisionObject3D:
			q.exclude = [(p as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		var ground_ok: bool = not hit.is_empty() \
				and absf(hit["position"].y - float(h["ground"])) < spawn_tolerance
		if ground_ok or float(h["t"]) > spawn_timeout:
			var y: float = hit["position"].y if ground_ok else float(h["ground"])
			p.global_position = Vector3(xz.x, _stand_height(y, p), xz.y)
			if h.get("revive", false):
				p.call("revive")
				p.call("protect", spawn_protection)
			_held.erase(peer_id)
			continue
		p.global_position = Vector3(xz.x, _stand_height(float(h["ground"]), p), xz.y)
		if p is CharacterBody3D:
			(p as CharacterBody3D).velocity = Vector3.ZERO

func _await_local_player() -> void:
	var id := str(multiplayer.get_unique_id())
	for i in 600:
		var n := players.get_node_or_null(id)
		if n != null and n.is_inside_tree():
			player = n
			_add_hud()
			var me := multiplayer.get_unique_id()
			_spawn_xz = _spawn_points.get(me, spawn_point_for(me))
			_ground_height = _restored_ground.get(me, biomes.height(_spawn_xz.x, _spawn_xz.y))
			if _restored_ground.has(me):
				_probe_up = 1.5
			_attach_viewer()
			_hold_player()
			return
		await get_tree().process_frame
	push_warning("HazoWorld: local player never appeared.")

var hud: HazoVitalsHud

func _add_hud() -> void:
	if hud != null:
		return
	hud = HazoVitalsHud.new()
	hud.name = "VitalsHud"
	hud.player = player
	add_child(hud)
	var items_hud := HazoInventoryHud.new()
	items_hud.name = "InventoryHud"
	items_hud.player = player
	add_child(items_hud)

func _find_land(hint: Vector2) -> Vector2:
	if biomes.height(hint.x, hint.y) > biomes.sea_level + 2.0:
		return hint
	var step := 40.0
	for i in range(1, 400):
		var a: float = float(i) * 2.399963
		var r: float = step * sqrt(float(i))
		var p := hint + Vector2(cos(a), sin(a)) * r
		if absf(p.x) > biomes.map_size.x * 0.5 or absf(p.y) > biomes.map_size.y * 0.5:
			continue
		if biomes.height(p.x, p.y) > biomes.sea_level + 2.0:
			return p
	push_warning("HazoWorld: no land found near the spawn hint.")
	return hint

func _apply_view_distance() -> void:
	if terrain == null:
		return
	if &"view_distance" in terrain:
		terrain.set("view_distance", view_distance)
	elif &"max_view_distance" in terrain:
		terrain.set("max_view_distance", view_distance)
	if _viewer != null:
		_viewer.set("view_distance", view_distance)

	var env := _environment()
	if env != null:
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = float(view_distance) * fog_start_ratio
		env.fog_depth_end = float(view_distance) * 0.98
		env.fog_sky_affect = 0.0

	for light in find_children("*", "DirectionalLight3D", true, false):
		var sun := light as DirectionalLight3D
		sun.directional_shadow_max_distance = shadow_distance
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1 = 0.05
		sun.directional_shadow_split_2 = 0.15
		sun.directional_shadow_split_3 = 0.40
		sun.directional_shadow_blend_splits = true

func _environment() -> Environment:
	for n in find_children("*", "WorldEnvironment", true, false):
		return (n as WorldEnvironment).environment
	return null

func _sync_terrain_material() -> void:
	if terrain_material == null:
		return
	terrain_material.set_shader_parameter("map_extent", biomes.map_extent())
	terrain_material.set_shader_parameter("sea_level", biomes.sea_level)

static func _outline_vegetation(instancer: Node) -> void:
	var lib: Resource = instancer.get("library") if instancer != null else null
	if lib == null or not lib.has_method("get_all_item_ids"):
		return
	for id: int in lib.call("get_all_item_ids"):
		var item: Resource = lib.call("get_item", id)
		if item == null:
			continue
		for prop in [&"mesh", &"_mesh_lod1", &"_mesh_lod2", &"_mesh_lod3"]:
			var m = item.get(prop)
			if m is Mesh:
				HazoPackImport.add_outlines(m)
		var mo = item.get(&"material_override")
		if mo is Material:
			HazoPackImport.outline(mo)

func _place_water() -> void:
	if water == null:
		return
	var plane := water.mesh as PlaneMesh
	if plane == null:
		water.global_position.y = biomes.sea_level
		return
	var reach := _water_reach()
	plane.size = Vector2(reach, reach) * 2.0
	water.custom_aabb = AABB(
			Vector3(-reach, -8.0, -reach),
			Vector3(reach * 2.0, 16.0, reach * 2.0))
	_follow_water()

func _water_reach() -> float:
	if water_reach_override > 0.0:
		return water_reach_override
	var reach := float(view_distance) * 1.6
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		reach = maxf(reach, cam.far)
	return maxf(reach, 1200.0)

func _follow_water() -> void:
	if water == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		water.global_position.y = biomes.sea_level
		return
	var c := cam.global_position
	water.global_position = Vector3(
			snappedf(c.x, 64.0), biomes.sea_level, snappedf(c.z, 64.0))

func _process(delta: float) -> void:
	_follow_water()
	_keep_edits(delta)
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE:
		_autosave_t = 0.0
		_save_world_state()

func save_now() -> void:
	_save_world_state()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_world_state()

func _exit_tree() -> void:
	if current == self:
		current = null
	_save_world_state()
	Chat.active = false
	Voice.active = false
	Net.register_terrain_editor(Callable())
	Net.register_respawner(Callable())

func _apply_terrain_edit(position: Vector3, radius: float, add: bool) -> void:
	if terrain == null or not terrain.has_method("get_voxel_tool"):
		return
	var tool_ = terrain.call("get_voxel_tool")
	if tool_ == null:
		return
	if not add:
		_paint_dug(tool_, position, radius)
	tool_.set("channel", VoxelBuffer.CHANNEL_SDF)
	tool_.set("mode", VoxelTool.MODE_ADD if add else VoxelTool.MODE_REMOVE)
	tool_.call("do_sphere", position, radius)
	if ground_items != null:
		ground_items.resettle_near(position, radius + 1.0)

func _paint_dug(tool_: Object, at: Vector3, radius: float) -> void:
	if biomes == null or HazoSoil.family(int(biomes.height_and_zone(at.x, at.z).y)) \
			!= HazoBiomes.Biome.GRASSLAND:
		return
	var r := int(ceil(radius + 1.0))
	var c := Vector3i(at.round())
	if not bool(tool_.call("is_area_editable", AABB(Vector3(c - Vector3i.ONE * r), Vector3.ONE * (2 * r + 1)))):
		return
	tool_.set("channel", VoxelBuffer.CHANNEL_INDICES)
	var reach2 := (radius + 1.0) * (radius + 1.0)
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			for z in range(-r, r + 1):
				var v := c + Vector3i(x, y, z)
				if Vector3(v).distance_squared_to(at) > reach2:
					continue
				var idx := int(tool_.call("get_voxel", v))
				if idx >= 1 and idx <= HazoBiomes.Zone.ICELANDS + HazoBiomeGenerator.TEXTURE_INDEX_OFFSET:
					tool_.call("set_voxel", v, HazoBiomeGenerator.SUBSOIL_INDEX)

const EDIT_KEEP_RADIUS := 110.0
var _keep_t := 0.0
var _keep_cursor := 0

func _keep_edits(delta: float) -> void:
	_keep_t += delta
	if _keep_t < 0.25:
		return
	_keep_t = 0.0
	var list: Array = Net.terrain_edits
	if list.is_empty():
		return
	var centres: Array[Vector3] = []
	if multiplayer.is_server() and Session.players != null:
		for n in Session.players.get_children():
			if n is Node3D:
				centres.append((n as Node3D).global_position)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		centres.append(cam.global_position)
	if centres.is_empty():
		return
	var r2 := EDIT_KEEP_RADIUS * EDIT_KEEP_RADIUS
	for _k in mini(96, list.size()):
		_keep_cursor = (_keep_cursor + 1) % list.size()
		var e: Array = list[_keep_cursor]
		var at: Vector3 = e[0]
		var near := false
		for c in centres:
			if c.distance_squared_to(at) < r2:
				near = true
				break
		if not near:
			continue
		var v := terrain_sdf(at)
		var lost := v < 0.0 if not bool(e[2]) else (v > 0.0 and v < 1.0)
		if lost:
			_apply_terrain_edit(at, float(e[1]), bool(e[2]))

var _sdf_tool: Object

func terrain_sdf(at: Vector3) -> float:
	if _sdf_tool == null:
		if terrain == null or not terrain.has_method("get_voxel_tool"):
			return 1.0
		_sdf_tool = terrain.call("get_voxel_tool")
		_sdf_tool.set("channel", VoxelBuffer.CHANNEL_SDF)
	if _sdf_tool.has_method("get_voxel_f_interpolated"):
		return float(_sdf_tool.call("get_voxel_f_interpolated", at))
	return float(_sdf_tool.call("get_voxel_f", Vector3i(at.round())))

func surface_near(at: Vector3) -> float:
	const STEP := 0.5
	var y := at.y
	var v := terrain_sdf(Vector3(at.x, y, at.z))
	if v < 0.0:
		for i in 160:
			var y2 := y + STEP
			var v2 := terrain_sdf(Vector3(at.x, y2, at.z))
			if v2 >= 0.0:
				return lerpf(y, y2, -v / maxf(v2 - v, 0.0001))
			y = y2
			v = v2
		return NAN
	for i in 6:
		var y2 := y - STEP
		var v2 := terrain_sdf(Vector3(at.x, y2, at.z))
		if v2 < 0.0:
			return lerpf(y2, y, -v2 / maxf(v - v2, 0.0001))
		y = y2
		v = v2
	return NAN

func _attach_viewer() -> void:
	if not ClassDB.class_exists(&"VoxelViewer"):
		push_error("HazoWorld: the Voxel Tools extension is not loaded.")
		return
	var existing: Array[Node] = player.find_children("*", "VoxelViewer", true, false)
	if not existing.is_empty():
		_viewer = existing[0] as Node3D
		_viewer.set("view_distance", view_distance)
		_viewer.set("requires_collisions", true)
		_viewer.set("requires_visuals", true)
		return
	_viewer = ClassDB.instantiate(&"VoxelViewer")
	_viewer.name = "VoxelViewer"
	_viewer.set("view_distance", view_distance)
	_viewer.set("requires_collisions", true)
	_viewer.set("requires_visuals", true)
	player.add_child(_viewer)

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_hold_remote_players(delta)
		_check_borders()
	if _spawned or player == null or not multiplayer.is_server():
		return
	_waited += delta

	var ground := _probe_ground()
	if ground != Vector3.INF and absf(ground.y - _ground_height) < spawn_tolerance:
		player.global_position = Vector3(ground.x, _stand_height(ground.y), ground.z)
		_release()
		print("HazoWorld: spawned at %s (%s) after %.1fs"
				% [player.global_position,
				HazoBiomes.Biome.keys()[biomes.biome_at(_spawn_xz.x, _spawn_xz.y)], _waited])
		return

	if _waited > spawn_timeout:
		push_warning("HazoWorld: collision did not reach the spawn column in %.0fs; releasing the player anyway." % spawn_timeout)
		_release()
		return

	_hold_player()

func _hold_player() -> void:
	player.global_position = Vector3(_spawn_xz.x, _stand_height(_ground_height), _spawn_xz.y)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO

func _stand_height(ground: float, who: Node3D = null) -> float:
	return ground + _foot_offset(who if who != null else player) + 0.05

func _foot_offset(who: Node3D) -> float:
	if who == null:
		return 0.0
	if _cached_foot_offset >= 0.0:
		return _cached_foot_offset
	_cached_foot_offset = 0.0
	for n in who.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		var half := 0.0
		if cs.shape is CapsuleShape3D:
			half = (cs.shape as CapsuleShape3D).height * 0.5
		elif cs.shape is CylinderShape3D:
			half = (cs.shape as CylinderShape3D).height * 0.5
		elif cs.shape is BoxShape3D:
			half = (cs.shape as BoxShape3D).size.y * 0.5
		elif cs.shape is SphereShape3D:
			half = (cs.shape as SphereShape3D).radius
		else:
			continue
		_cached_foot_offset = half - cs.position.y
		break
	return _cached_foot_offset

func _release() -> void:
	_spawned = true
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	player_spawned.emit(player.global_position)

func _surroundings_loaded() -> bool:
	var space := get_world_3d().direct_space_state
	for i in 8:
		var a: float = TAU * float(i) / 8.0
		var x: float = _spawn_xz.x + cos(a) * spawn_clearance_radius
		var z: float = _spawn_xz.y + sin(a) * spawn_clearance_radius
		var expected: float = biomes.height(x, z)
		if expected < biomes.sea_level:
			continue
		var q := PhysicsRayQueryParameters3D.create(
				Vector3(x, expected + 20.0, z), Vector3(x, expected - 20.0, z))
		if player is CollisionObject3D:
			q.exclude = [(player as CollisionObject3D).get_rid()]
		if space.intersect_ray(q).is_empty():
			return false
	return true

func _probe_ground() -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := Vector3(_spawn_xz.x, _ground_height + _probe_up, _spawn_xz.y)
	var to := Vector3(_spawn_xz.x, _ground_height - 30.0, _spawn_xz.y)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3.INF
