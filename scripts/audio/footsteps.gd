class_name HazoFootsteps
extends Node

const DIR := "res://assets/sfx/footsteps/"
const SURFACES := ["grass", "dirt", "gravel", "stone", "wood", "metal", "concrete"]
const HEARD := 30.0
const VOLUME := -7.0
const CROUCHED := -9.0
const CRAWLING := -15.0
const HARD_LANDING := 2.5

static var _streams := {}
static var count_headless := false
static var counted := {}

var player: HazoPlayer
var _last := Vector3.INF
var _walked := 0.0
var _was := -1
var _top := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	player = get_parent() as HazoPlayer
	_rng.randomize()
	set_process(player != null and (DisplayServer.get_name() != "headless" or count_headless))

func _process(_delta: float) -> void:
	if player.is_dead():
		_last = Vector3.INF
		_was = -1
		return
	var at := player.global_position
	var st := player.net_state
	if st != _was:
		if _was == HazoPlayer.State.AIRBORNE and st == HazoPlayer.State.GROUNDED:
			_step(at, 2.0)
			if _top - at.y > HARD_LANDING and DisplayServer.get_name() != "headless":
				_play(at, load("res://assets/sfx/world/land.ogg"), VOLUME - 2.0)
		if st == HazoPlayer.State.SWIMMING and _was != -1 and DisplayServer.get_name() != "headless":
			_play(at, load("res://assets/sfx/world/splash.ogg"),
					VOLUME - (0.0 if _was == HazoPlayer.State.AIRBORNE else 8.0))
		_was = st
		_top = at.y
	if st == HazoPlayer.State.AIRBORNE:
		_top = maxf(_top, at.y)
	if _last == Vector3.INF:
		_last = at
		return
	var moved := Vector2(at.x - _last.x, at.z - _last.z).length()
	_last = at
	if moved > 3.0 or st != HazoPlayer.State.GROUNDED:
		_walked = 0.0
		return
	_walked += moved
	var speed := moved / maxf(get_process_delta_time(), 0.001)
	if _walked >= stride(speed):
		_walked = 0.0
		var db := 0.0
		if player.net_crawling:
			db = CRAWLING
		elif player.net_crouching:
			db = CROUCHED
		elif speed > 8.0:
			db = 2.0
		_step(at, db)

static func stride(speed: float) -> float:
	return clampf(0.55 + speed * 0.22, 0.9, 2.8)

func _step(at: Vector3, db: float) -> void:
	counted[player.owner_peer] = int(counted.get(player.owner_peer, 0)) + 1
	if DisplayServer.get_name() == "headless":
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(at) > HEARD:
		return
	var list := streams(surface_under(player, at))
	if list.is_empty():
		return
	_play(at, list[_rng.randi() % list.size()], VOLUME + db)

func _play(at: Vector3, s: AudioStream, db: float) -> void:
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.unit_size = 5.0
	p.max_distance = HEARD
	p.pitch_scale = _rng.randf_range(0.92, 1.08)
	player.add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)

static func streams(surface: String) -> Array:
	if _streams.has(surface):
		return _streams[surface]
	var out := []
	var i := 1
	while ResourceLoader.exists("%s%s_%d.ogg" % [DIR, surface, i]):
		out.append(load("%s%s_%d.ogg" % [DIR, surface, i]))
		i += 1
	_streams[surface] = out
	return out

static func surface_under(body: Node3D, at: Vector3) -> String:
	var space := body.get_world_3d().direct_space_state if body.is_inside_tree() else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 1.2, 1)
		if body is CollisionObject3D:
			q.exclude = [(body as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var c := hit["collider"] as Node
			if c != null and c.has_meta(&"structure") and HazoBuilding.current != null:
				var p: Dictionary = HazoBuilding.current.pieces.get(int(c.get_meta(&"structure")), {})
				return piece_surface(StringName(p.get("type", "")))
			var n := c
			while n != null:
				if n is HazoMonument:
					return "concrete"
				n = n.get_parent()
			at = hit["position"]
	var w := HazoWorld.current
	if w == null or w.biomes == null:
		return "dirt"
	if w.biomes.roads != null:
		var r: Vector4 = w.biomes.roads.sample(at.x, at.z)
		if r.w > 0.5 and int(r.z) == HazoRoads.Paint.PAVED:
			return "concrete"
		if r.w > 0.5 and int(r.z) == HazoRoads.Paint.DIRT:
			return "dirt"
	match HazoSoil.material_at(w.biomes, at + Vector3.DOWN * 0.15):
		HazoSoil.GRASS:
			return "grass"
		HazoSoil.GRAVEL:
			return "gravel"
		HazoSoil.STONE, HazoSoil.ICE, HazoSoil.TERRACOTTA:
			return "stone"
	return "dirt"

static func piece_surface(type: StringName) -> String:
	var s := String(type)
	if s.begins_with("scrap") or s.begins_with("metal") or s.contains("sheet"):
		return "metal"
	if s.begins_with("adobe") or s.contains("cobble") or s.contains("stone") \
			or s.contains("clay") or s.contains("concrete"):
		return "stone"
	return "wood"
