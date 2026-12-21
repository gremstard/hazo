class_name HazoMetalVeins
extends Node3D

const CELL := 12.0
const RADIUS := 3
const KEEP := 4
const PER_FRAME := 24
const CHANCE := 0.3
const MOUTH_CHANCE := 0.85
const MOUTH_DEPTH := 30.0
const REFILL := 3600.0
const WEIGHTS := [6.0, 3.0, 1.0]

var biomes: HazoBiomes
var _cells := {}
var _bodies := {}
var _queue: Array[Vector3i] = []
var _queued := {}
var _tick := 0.0
var dry_until := {}

static var current: HazoMetalVeins

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

static func band(b: HazoBiomes, x: float, z: float) -> float:
	return b.cave_depth(x, z) / 3.0

static func key_of(c: Vector3i) -> String:
	return "vein:%d:%d:%d" % [c.x, c.y, c.z]

static func cell_of_key(key: String) -> Vector3i:
	var p := key.split(":")
	if p.size() != 4:
		return Vector3i(0, 1 << 20, 0)
	return Vector3i(int(p[1]), int(p[2]), int(p[3]))

static func at_cell(b: HazoBiomes, c: Vector3i) -> Dictionary:
	if b == null or not b.caves_enabled or b.flat:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%d|%d|%d" % [b.seed, c.x, c.y, c.z])
	var p := (Vector3(c) + Vector3(rng.randf(), rng.randf(), rng.randf())) * CELL
	var hz: Vector2 = b.height_and_zone(p.x, p.z)
	var surface := hz.x
	var depth := surface - p.y
	if depth < 3.0 or depth > band(b, p.x, p.z):
		return {}
	var entrance := b.has_entrance(p.x, p.z)
	var chance := MOUTH_CHANCE if entrance and depth < MOUTH_DEPTH else CHANCE
	if rng.randf() > chance:
		return {}
	var profile := b.cave_profile(int(hz.y))
	if profile.x <= 0.0:
		return {}
	var floor_y := b.floor_at(p.x, p.z, surface)
	if b.cave_sdf(p.x, p.y, p.z, surface, profile, entrance, floor_y) < 0.6:
		return {}
	var y := p.y
	var found := false
	for _i in 28:
		y -= 0.5
		if b.cave_sdf(p.x, y, p.z, surface, profile, entrance, floor_y) <= 0.0:
			found = true
			break
	if not found:
		return {}
	var size := rng.randf_range(0.6, 1.2)
	return {"pos": Vector3(p.x, y + 0.15, p.z), "metal": _pick(rng), "size": size,
			"full": 6 + roundi(size * 8.0), "key": key_of(c)}

const SULFUR := 0.2
const C_SULFUR := Color(0.88, 0.80, 0.22)

const GRAPHITE := 0.4
const C_GRAPHITE := Color(0.30, 0.31, 0.35)

static func _pick(rng: RandomNumberGenerator) -> StringName:
	if rng.randf() < SULFUR:
		return &"sulfur"
	var total := 0.0
	for m in HazoAlloys.METALS:
		total += float(WEIGHTS[int(HazoAlloys.METALS[m]["rarity"])])
	var r := rng.randf() * total
	for m in HazoAlloys.METALS:
		r -= float(WEIGHTS[int(HazoAlloys.METALS[m]["rarity"])])
		if r <= 0.0:
			if m == &"carbon" and rng.randf() < GRAPHITE:
				return &"graphite"
			return m
	return &"iron"

static func nugget_of(metal: StringName) -> StringName:
	if metal == &"sulfur" or metal == &"graphite":
		return metal
	return &"coal" if metal == &"carbon" else StringName(str(metal) + "_nugget")

static func color_of(metal: StringName) -> Color:
	if metal == &"graphite":
		return C_GRAPHITE
	return C_SULFUR if metal == &"sulfur" else HazoAlloys.METALS[metal]["color"]

static func dug_nugget(b: HazoBiomes, at: Vector3, rng: RandomNumberGenerator) -> StringName:
	if b == null:
		return &""
	var depth := b.height(at.x, at.z) - at.y
	if depth < 3.0 or depth > band(b, at.x, at.z) or rng.randf() > 0.06:
		return &""
	return nugget_of(_pick(rng))

func _process(delta: float) -> void:
	if biomes == null:
		return
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		_look_round()
	var n := 0
	while not _queue.is_empty() and n < PER_FRAME:
		var c: Vector3i = _queue.pop_back()
		_queued.erase(c)
		n += 1
		if not _cells.has(c):
			_cells[c] = at_cell(biomes, c)
		if not (_cells[c] as Dictionary).is_empty() and not _bodies.has(c):
			_show(c, _cells[c])
	_refill()

func _look_round() -> void:
	var centres: Array[Vector3i] = []
	if Session.players != null:
		for n in Session.players.get_children():
			var pl := n as HazoPlayer
			if pl == null:
				continue
			if multiplayer.multiplayer_peer == null or multiplayer.is_server() \
					or pl.owner_peer == multiplayer.get_unique_id():
				centres.append(Vector3i((pl.global_position / CELL).floor()))
	for c in centres:
		for x in range(-RADIUS, RADIUS + 1):
			for y in range(-RADIUS, RADIUS + 1):
				for z in range(-RADIUS, RADIUS + 1):
					var k := c + Vector3i(x, y, z)
					if not _cells.has(k) and not _queued.has(k):
						_queue.append(k)
						_queued[k] = true
	for k in _bodies.keys():
		var near := false
		for c in centres:
			var d: Vector3i = (k as Vector3i) - c
			if absi(d.x) <= KEEP and absi(d.y) <= KEEP and absi(d.z) <= KEEP:
				near = true
				break
		if not near:
			(_bodies[k] as Node).queue_free()
			_bodies.erase(k)
	if _cells.size() > 20000:
		_cells.clear()

func _show(c: Vector3i, v: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.name = "Vein"
	body.set_meta(&"vein", v["key"])
	var s := float(v["size"])
	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = s * 0.5
	shape.shape = sph
	body.add_child(shape)
	var rock := MeshInstance3D.new()
	rock.mesh = HazoItemModels.build([{"shape": "ball", "r": s * 0.5, "color": Color(0.36, 0.35, 0.34)}])
	rock.scale = Vector3(1.0, 0.7, 1.0)
	body.add_child(rock)
	var col: Color = color_of(v["metal"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(v["key"])
	var parts := []
	for _i in 9:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.05, 0.9), rng.randf_range(-1, 1)).normalized()
		parts.append({"shape": "box", "size": Vector3.ONE * s * rng.randf_range(0.18, 0.3),
				"at": Vector3(d.x, d.y * 0.7, d.z) * s * 0.48, "rot": Vector3(rng.randf() * 90, rng.randf() * 90, 0),
				"color": col, "emit": 0.6})
	var metal := MeshInstance3D.new()
	metal.name = "Metal"
	metal.mesh = HazoItemModels.build(parts)
	body.add_child(metal)
	add_child(body)
	body.global_position = v["pos"]
	_bodies[c] = body
	metal.visible = not dry_until.has(v["key"])

func _refill() -> void:
	if dry_until.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	for k in dry_until.keys():
		if now >= float(dry_until[k]):
			dry_until.erase(k)
			_set_bare(k, false)

func _set_bare(key: String, bare: bool) -> void:
	var c := cell_of_key(key)
	if _bodies.has(c):
		var m := (_bodies[c] as Node).get_node_or_null(^"Metal") as Node3D
		if m != null:
			m.visible = not bare

func on_dry(key: String, left: float) -> void:
	dry_until[key] = Time.get_ticks_msec() / 1000.0 + left
	_set_bare(key, true)

func vein(key: String) -> Dictionary:
	var c := cell_of_key(key)
	if not _cells.has(c):
		_cells[c] = at_cell(biomes, c)
	return _cells[c]
