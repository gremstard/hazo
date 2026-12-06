class_name HazoCracks
extends Node3D

const RENDER_LAYER := 1 << 11
const MAX_PER_ROCK := 4
const ROCK_SIZE := 0.75
const GROUND_SIZE := 1.5
const ROCK_ALPHA := Vector2(0.25, 0.85)
const GROUND_ALPHA := Vector2(0.12, 0.55)
const GROUND_LIFE := 40.0
const GROUND_FADE := 4.0

static var _rock_tex: Texture2D
static var _ground_tex: Texture2D

var _ground := {}
var _rocks := {}

func _ready() -> void:
	if _rock_tex == null:
		_rock_tex = load("res://assets/crack_decal.png")
		_ground_tex = load("res://assets/crack_ground.png")
	Net.register_cracks(self)

func _exit_tree() -> void:
	Net.register_cracks(null)

func show_crack(key: String, point: Vector3, normal: Vector3, damage: float, ground: bool) -> void:
	if Net.dedicated:
		return
	if ground:
		_ground_crack(key, point, normal, damage)
	else:
		_rock_crack(key, point, normal, damage, true)

func _ground_crack(key: String, point: Vector3, normal: Vector3, damage: float) -> void:
	var g: Dictionary = _ground.get(key, {})
	if damage >= 1.0:
		if not g.is_empty():
			(g["decal"] as Node).queue_free()
			_ground.erase(key)
		return
	if g.is_empty():
		var d := _decal(_ground_tex, GROUND_SIZE, 0.9)
		add_child(d)
		d.global_transform = Transform3D(_facing(normal, randf() * TAU), point)
		g = {"decal": d}
		_ground[key] = g
	g["t"] = 0.0
	g["a"] = lerpf(GROUND_ALPHA.x, GROUND_ALPHA.y, damage)
	(g["decal"] as Decal).modulate.a = g["a"]

func _rock_crack(key: String, point: Vector3, normal: Vector3, damage: float, retry: bool) -> void:
	var root := _rock_root(key)
	if root == null:
		if retry:
			get_tree().create_timer(0.15).timeout.connect(
					_rock_crack.bind(key, point, normal, damage, false))
		return
	var list: Array = _rocks.get(key, [])
	list = list.filter(func(d): return is_instance_valid(d))
	var near := false
	for d in list:
		if (d as Decal).global_position.distance_to(point) < ROCK_SIZE * 0.35:
			near = true
			break
	if not near and list.size() < MAX_PER_ROCK:
		var d := _decal(_rock_tex, ROCK_SIZE, 0.6)
		d.cull_mask = RENDER_LAYER
		root.add_child(d)
		d.global_transform = Transform3D(_facing(normal, randf() * TAU), point)
		list.append(d)
	_rocks[key] = list
	var a := lerpf(ROCK_ALPHA.x, ROCK_ALPHA.y, damage)
	for d in list:
		(d as Decal).modulate.a = a

func clear_rock(key: String) -> void:
	for d in _rocks.get(key, []):
		if is_instance_valid(d):
			(d as Node).queue_free()
	_rocks.erase(key)

func _rock_root(key: String) -> Node3D:
	if Net.worked == null:
		return null
	var c: Dictionary = Net.worked._copies.get(key, {})
	return c.get("root") as Node3D

static func _decal(tex: Texture2D, size: float, depth: float) -> Decal:
	var d := Decal.new()
	d.texture_albedo = tex
	d.size = Vector3(size, depth, size)
	d.albedo_mix = 1.0
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.distance_fade_enabled = true
	d.distance_fade_begin = 25.0
	d.distance_fade_length = 10.0
	return d

static func _facing(normal: Vector3, spin: float) -> Basis:
	var y := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z).rotated(y, spin)

func _process(delta: float) -> void:
	for key in _ground.keys():
		var g: Dictionary = _ground[key]
		g["t"] = float(g["t"]) + delta
		var left := GROUND_LIFE - float(g["t"])
		if left <= 0.0:
			(g["decal"] as Node).queue_free()
			_ground.erase(key)
		elif left < GROUND_FADE:
			(g["decal"] as Decal).modulate.a = float(g["a"]) * left / GROUND_FADE
