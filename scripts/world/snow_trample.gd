class_name HazoSnowTrample
extends Node

const RES := 512
const SIZE := 64.0
const RECENTER := 14.0
const CONTACT := 0.40
const FOOT_RADIUS := 0.17
const SLIDE_RADIUS := 0.45

@export_range(0.0, 1.0, 0.01) var compression_factor: float = 0.78
@export var decompress_speed: float = 0.012
@export var decompress_offset_speed: float = 0.02

var world: Node
var snow_material: ShaderMaterial
var climate: Image
var map_extent := Vector2.ONE

var _img: Image
var _tex: ImageTexture
var _origin := Vector2(-SIZE * 0.5, -SIZE * 0.5)
var _touched: Dictionary = {}
var _dirty := false
var _feet_cache: Dictionary = {}
const REFILL_TICK := 0.25
const UPLOAD_TICK := 1.0 / 30.0
var _refill_t := 0.0
var _upload_t := 0.0

func _ready() -> void:
	_img = Image.create_empty(RES, RES, false, Image.FORMAT_RGBA8)
	_img.fill(_untouched())
	_tex = ImageTexture.create_from_image(_img)
	_push_params()

func _untouched() -> Color:
	return Color(0.0, 0.5, 0.5, 1.0)

func _physics_process(delta: float) -> void:
	if world == null or snow_material == null:
		return
	var me: Node3D = world.get("player")
	if me != null and me.is_inside_tree():
		_follow(Vector2(me.global_position.x, me.global_position.z))

	var players = Session.players.get_children() if Session.players else []
	for p in players:
		if p is Node3D and (p as Node3D).is_inside_tree():
			_stamp_player(p)

	_refill_t += delta
	if _refill_t >= REFILL_TICK:
		_refill(_refill_t)
		_refill_t = 0.0
	_upload_t += delta
	if _dirty and _upload_t >= UPLOAD_TICK:
		_tex.update(_img)
		_dirty = false
		_upload_t = 0.0

func _follow(at: Vector2) -> void:
	var centre := _origin + Vector2(SIZE, SIZE) * 0.5
	if centre.distance_to(at) < RECENTER:
		return
	var texel := SIZE / RES
	var shift := Vector2i(((at - centre) / texel).round())
	var moved := Image.create_empty(RES, RES, false, Image.FORMAT_RGBA8)
	moved.fill(_untouched())
	moved.blit_rect(_img, Rect2i(shift, Vector2i(RES, RES)), Vector2i.ZERO)
	_img = moved
	var kept := {}
	for k in _touched:
		var nk: Vector2i = k - shift
		if nk.x >= 0 and nk.y >= 0 and nk.x < RES and nk.y < RES:
			kept[nk] = _touched[k]
	_touched = kept
	_origin += Vector2(shift) * texel
	_dirty = true
	_push_params()

func _push_params() -> void:
	if snow_material == null:
		return
	snow_material.set_shader_parameter("trample_map", _tex)
	snow_material.set_shader_parameter("trample_origin", _origin)
	snow_material.set_shader_parameter("trample_size", SIZE)

func _feet_of(p: Node3D) -> Array:
	if _feet_cache.has(p) and is_instance_valid(p):
		return _feet_cache[p]
	var feet := []
	for sk in p.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		for i in skel.get_bone_count():
			var n := skel.get_bone_name(i).to_lower()
			if n.contains("foot") and not n.contains("toe"):
				feet.append([skel, i])
	_feet_cache[p] = feet
	return feet

func _stamp_player(p: Node3D) -> void:
	var biomes: HazoBiomes = world.get("biomes")
	if biomes == null:
		return
	var feet := _feet_of(p)
	var state: int = int(p.get("net_state")) if p.get("net_state") != null else -1
	var ploughing: bool = state == HazoPlayer.State.SLIDING \
			or state == HazoPlayer.State.ROLLING
	if feet.is_empty() or ploughing:
		var pos := p.global_position
		if pos.y - biomes.height(pos.x, pos.z) < CONTACT + 0.9:
			_stamp(Vector2(pos.x, pos.z), SLIDE_RADIUS if ploughing else FOOT_RADIUS * 1.6)
		return
	for f in feet:
		var skel: Skeleton3D = f[0]
		var at: Vector3 = skel.global_transform * skel.get_bone_global_pose(f[1]).origin
		if at.y - biomes.height(at.x, at.z) < CONTACT:
			_stamp(Vector2(at.x, at.z), FOOT_RADIUS)

func _cover_at(xz: Vector2) -> float:
	if climate == null:
		return 1.0
	var u := clampf(xz.x / (map_extent.x * 2.0) + 0.5, 0.0, 0.9999)
	var v := clampf(xz.y / (map_extent.y * 2.0) + 0.5, 0.0, 0.9999)
	return climate.get_pixel(int(u * climate.get_width()), int(v * climate.get_height())).r

func _stamp(xz: Vector2, radius: float) -> void:
	if _cover_at(xz) < 0.02:
		return
	var c := (xz - _origin) / SIZE * RES
	var r := radius / SIZE * RES
	for py in range(int(c.y - r - 1.0), int(c.y + r + 2.0)):
		if py < 0 or py >= RES:
			continue
		for px in range(int(c.x - r - 1.0), int(c.x + r + 2.0)):
			if px < 0 or px >= RES:
				continue
			var d := Vector2(px + 0.5, py + 0.5) - c
			var f := 1.0 - d.length() / maxf(r, 0.001)
			if f <= 0.0:
				continue
			f = smoothstep(0.0, 0.6, f)
			var target := 1.0 - compression_factor * f
			var px_col := _img.get_pixel(px, py)
			if target >= px_col.a:
				continue
			var dir := d.normalized() if d.length_squared() > 1e-6 else Vector2.ZERO
			var push := dir * (1.0 - f) * 0.5 + Vector2(0.5, 0.5)
			_img.set_pixel(px, py, Color(0.0, push.x, push.y, target))
			_touched[Vector2i(px, py)] = target
			_dirty = true

func _refill(delta: float) -> void:
	if _touched.is_empty():
		return
	var done := []
	for k in _touched:
		var comp: float = minf(float(_touched[k]) + delta * decompress_speed, 1.0)
		var col := _img.get_pixel(k.x, k.y)
		var g := move_toward(col.g, 0.5, delta * decompress_offset_speed)
		var b := move_toward(col.b, 0.5, delta * decompress_offset_speed)
		if comp >= 1.0:
			_img.set_pixel(k.x, k.y, _untouched())
			done.append(k)
		else:
			_img.set_pixel(k.x, k.y, Color(0.0, g, b, comp))
			_touched[k] = comp
	for k in done:
		_touched.erase(k)
	_dirty = true
