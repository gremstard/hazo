class_name HazoBiomes
extends Resource

enum Biome { GRASSLAND, COASTAL, DESERT, MOUNTAINS }
const BIOME_COUNT := 4

enum Zone {
	GRASS_EDGE = 0, COASTAL_SHORE = 1, DESERT_NATURAL = 2, MOUNTAINS = 3,
	COASTAL_MID = 4, COASTAL_INLAND = 5,
	GRASS_MID = 6, GRASS_CORE = 7,
	DESERT_DUNES = 8,
	SNOW_GRASS = 9, SNOW_COAST = 10, SNOW_DESERT = 11,
	ICELANDS = 12,
	UNDERGROUND = 13,
}
const ZONE_COUNT := 14
const WEIGHT_EPSILON := 0.002

@export_group("World")
@export var map_size: Vector2 = Vector2(4200.0, 2800.0):
	set(v):
		map_size = v
		emit_changed()
@export var border_falloff: float = 260.0
@export var sea_level: float = 0.0
@export var flat := false
@export var flat_height := 3.0
@export var roads_enabled := true:
	set(v):
		roads_enabled = v
		_dirty = true
@export var seed: int = 1337:
	set(v):
		seed = v
		_dirty = true
		emit_changed()

@export_group("Landmass")
@export_range(0, 8) var map_type: int = 0:
	set(v):
		map_type = v
		_dirty = true
@export var continent_period: float = 1500.0
@export var continent_amplitude: float = 42.0
@export_range(-0.5, 1.0) var land_bias: float = 0.10
@export_range(0.0, 0.6, 0.01) var coast_warp: float = 0.25
@export var ocean_depth: float = 30.0

@export_group("Biome regions")
@export var climate_period: float = 1250.0
@export_range(-1.0, 1.0) var desert_bias: float = -0.06
@export var mountain_period: float = 1050.0
@export_range(-1.0, 1.0) var mountain_bias: float = -0.18
@export var region_blend: float = 0.18
@export var coastal_band: float = 28.0
@export var coast_break_period: float = 520.0
@export_range(-1.0, 1.0, 0.01) var coast_break_bias: float = 0.32
@export var hybrid_period: float = 760.0
@export_range(-1.0, 1.0, 0.01) var hybrid_bias: float = 0.52
@export_range(0.0, 0.5, 0.01) var hybrid_mix: float = 0.2
const HYBRID_PATCH_CUT := 0.31
@export var hybrid_patch_period: float = 16.0
@export var shore_top: float = 2.5
@export var coastal_mid_top: float = 8.0

@export_group("Grassland layers")
@export_range(0.0, 1.0, 0.01) var grass_mid_weight: float = 0.55
@export_range(0.0, 1.0, 0.01) var grass_core_weight: float = 0.84

@export_group("Desert areas")
@export var desert_dunes_period: float = 900.0
@export_range(-1.0, 1.0, 0.01) var desert_dunes_bias: float = 0.05

@export_group("Biome profiles")
@export var grassland_curve: Curve
@export var grassland_period: float = 190.0
@export var grassland_amplitude: float = 20.0

@export var coastal_curve: Curve
@export var coastal_period: float = 70.0
@export var coastal_amplitude: float = 2.2

@export var desert_curve: Curve
@export var desert_period: float = 130.0
@export var desert_amplitude: float = 17.0

@export var mountain_curve: Curve
@export var mountain_ridge_period: float = 430.0
@export var mountain_amplitude: float = 130.0

@export_group("Climate")
@export var equator_temp: float = 34.0
@export var pole_temp: float = -45.0
@export var latitude_curve: float = 1.6
@export var lapse_rate: float = 0.09
@export var desert_heat: float = 7.0
@export_range(0.0, 1.0, 0.01) var coast_mildness: float = 0.25
@export var coast_mild_temp: float = 14.0
@export var mountain_cold: float = 24.0
@export var snow_start_temp: float = 1.5
@export var snow_full_temp: float = -4.0
@export var snow_zone_temp: float = -1.0

@export_group("Icelands")
@export var icelands_depth: float = 300.0
@export var icelands_blend: float = 110.0
@export var icelands_height: float = 2.4

@export_group("Caves")
@export var caves_enabled: bool = true
@export var cave_period: float = 110.0
@export_range(0.01, 0.4, 0.005) var cave_radius: float = 0.095
@export var cave_squash: float = 2.0
@export var cave_floor: float = -150.0
@export var cave_depth_min: float = 200.0
@export var cave_depth_max: float = 450.0
@export var cave_depth_period: float = 900.0
@export var cave_roof_depth: float = 5.0
@export var entrance_period: float = 380.0
@export_range(0.0, 1.0, 0.01) var entrance_threshold: float = 0.58
@export var cave_gain: float = 34.0
@export var cave_max_lod: int = 1

@export_group("Detail")
@export var detail_period: float = 38.0
@export var detail_amplitude: float = 1.1

var _continent := FastNoiseLite.new()
var _climate := FastNoiseLite.new()
var _mountainness := FastNoiseLite.new()
var _grass := FastNoiseLite.new()
var _coast := FastNoiseLite.new()
var _coast_break := FastNoiseLite.new()
var _hybrid := FastNoiseLite.new()
var _partner := FastNoiseLite.new()
var _hybrid_patch := FastNoiseLite.new()
var _dune := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _dunes := FastNoiseLite.new()
var _cave_a := FastNoiseLite.new()
var _cave_b := FastNoiseLite.new()
var _entrance := FastNoiseLite.new()
var _cave_depth := FastNoiseLite.new()
var _shape_noise := FastNoiseLite.new()
var _river := FastNoiseLite.new()
var _selector := FastNoiseLite.new()
var _side := 0
var _phase := 0.0
var _random_a := 1
var _random_b := 3
var _dirty := true
var roads: HazoRoads

func _init() -> void:
	if grassland_curve == null:
		grassland_curve = _curve([Vector2(0, 0.12), Vector2(0.45, 0.38), Vector2(1, 0.95)])
	if coastal_curve == null:
		coastal_curve = _curve([Vector2(0, 0.0), Vector2(0.6, 0.25), Vector2(1, 0.6)])
	if desert_curve == null:
		desert_curve = _curve([Vector2(0, 0.0), Vector2(0.4, 0.08), Vector2(0.75, 0.55), Vector2(1, 1.0)])
	if mountain_curve == null:
		mountain_curve = _curve([Vector2(0, 0.0), Vector2(0.5, 0.12), Vector2(0.8, 0.45), Vector2(1, 1.0)])

func _curve(points: Array) -> Curve:
	var c := Curve.new()
	c.min_value = 0.0
	c.max_value = 1.0
	for p in points:
		c.add_point(p)
	return c

func ensure_ready() -> void:
	_setup()
	for c in [grassland_curve, coastal_curve, desert_curve, mountain_curve]:
		if c != null:
			c.bake()

func _setup() -> void:
	if not _dirty:
		return
	_dirty = false
	_init_noise(_continent, seed, continent_period, 4)
	_continent.domain_warp_enabled = coast_warp > 0.0
	if coast_warp > 0.0:
		var warp_wavelength: float = continent_period * 0.75
		_continent.domain_warp_frequency = 1.0 / maxf(warp_wavelength, 0.001)
		_continent.domain_warp_amplitude = coast_warp * warp_wavelength
		_continent.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_NONE
	_init_noise(_climate, seed + 101, climate_period, 2)
	_init_noise(_mountainness, seed + 505, mountain_period, 2)
	_init_noise(_grass, seed + 202, grassland_period, 4)
	_init_noise(_coast, seed + 606, coastal_period, 2)
	_init_noise(_coast_break, seed + 909, coast_break_period, 2)
	_init_noise(_hybrid, seed + 1001, hybrid_period, 1)
	_init_noise(_partner, seed + 1102, hybrid_period * 1.4, 1)
	_init_noise(_hybrid_patch, seed + 1203, hybrid_patch_period, 2)
	_init_noise(_dune, seed + 303, desert_period, 2)
	_init_noise(_ridge, seed + 707, mountain_ridge_period, 3)
	_init_noise(_detail, seed + 404, detail_period, 3)
	_init_noise(_dunes, seed + 808, desert_dunes_period, 2)
	_init_noise(_cave_a, seed + 901, cave_period, 1)
	_init_noise(_cave_b, seed + 902, cave_period, 1)
	_init_noise(_entrance, seed + 903, entrance_period, 2)
	_init_noise(_cave_depth, seed + 904, cave_depth_period, 1)
	_init_noise(_shape_noise, seed + 1001, 560.0, 3)
	_init_noise(_river, seed + 1002, RIVER_PERIOD, 2)
	_init_noise(_selector, seed + 1003, 1700.0, 2)
	var r := RandomNumberGenerator.new()
	r.seed = seed * 7919 + 17
	_side = r.randi() % 4
	_phase = r.randf() * TAU
	_random_a = r.randi() % 8
	_random_b = (_random_a + 1 + r.randi() % 7) % 8
	roads = null
	if roads_enabled and not flat:
		roads = HazoRoads.build(self)

func _init_noise(n: FastNoiseLite, s: int, period: float, octaves: int) -> void:
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 1.0 / maxf(period, 0.001)
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves

func land_mask(x: float, z: float) -> float:
	var dx: float = maxf(0.0, absf(x) - map_size.x * 0.5)
	var dz: float = maxf(0.0, absf(z) - map_size.y * 0.5)
	if dx <= 0.0 and dz <= 0.0:
		return 1.0
	return 1.0 - smoothstep(0.0, border_falloff, sqrt(dx * dx + dz * dz))

func base_height(x: float, z: float) -> float:
	if flat:
		return sea_level + flat_height
	return _base_and_river(x, z).x

func _base_and_river(x: float, z: float) -> Vector2:
	_setup()
	var mask := land_mask(x, z)
	var shape := _shape_at(map_type, x, z)
	var land: float = (_continent.get_noise_2d(x, z) * shape.y + shape.x + land_bias) \
			* continent_amplitude
	var base: float = sea_level + land * mask - (1.0 - mask) * ocean_depth
	if shape.z <= 0.0:
		return Vector2(base, 0.0)
	var carve: float = shape.z * (1.0 - smoothstep(18.0, 40.0, base - sea_level))
	return Vector2(lerpf(base, minf(base, sea_level - 3.0), carve), carve)

func fresh_water(x: float, z: float) -> bool:
	_setup()
	if _base_and_river(x, z).y >= 0.35:
		return true
	return _inland_water(map_type, x, z) >= 0.5

func _inland_water(type: int, x: float, z: float) -> float:
	match type:
		HazoWorldFile.MapType.FULL_WORLD:
			return 1.0
		HazoWorldFile.MapType.RANDOM:
			var t: float = smoothstep(-0.15, 0.15, _selector.get_noise_2d(x, z))
			return lerpf(_inland_water(_random_a, x, z), _inland_water(_random_b, x, z), t)
	return 0.0

const RIVER_HALF_WIDTH := 7.0
const RIVER_VALLEY := 45.0
const RIVER_DEPTH := 2.5
const RIVER_FREEZE_TEMP := -2.0
const RIVER_ICE_LIFT := 0.25
const RIVER_PERIOD := 900.0
const RIVER_METRES := RIVER_PERIOD / 2.9

func _shape_at(type: int, x: float, z: float) -> Vector3:
	var u: float = x / (map_size.x * 0.5)
	var v: float = z / (map_size.y * 0.5)
	var a := u
	var b := v
	var b_metres: float = map_size.y * 0.5
	match _side:
		1: a = -u
		2:
			a = v
			b = u
			b_metres = map_size.x * 0.5
		3:
			a = -v
			b = u
			b_metres = map_size.x * 0.5
	var r: float = sqrt(u * u + v * v)
	match type:
		HazoWorldFile.MapType.ARCHIPELAGO:
			return Vector3(_shape_noise.get_noise_2d(x, z) * 0.95 - 0.16, 0.35, 0.0)
		HazoWorldFile.MapType.FULL_WORLD:
			var lake: float = smoothstep(-0.32, -0.55, _shape_noise.get_noise_2d(x, z))
			return Vector3(0.36 - lake * 0.95, 0.55, _noise_river(x, z))
		HazoWorldFile.MapType.ISLAND:
			return Vector3(clampf((0.72 - r) * 1.6, -0.6, 0.45), 0.5, 0.0)
		HazoWorldFile.MapType.ATOLL:
			var ring: float = clampf((0.1 - absf(r - 0.62)) * 4.0, -0.6, 0.35)
			var lagoon: float = -0.42 if r < 0.55 else -0.6
			return Vector3(maxf(ring, lagoon), 0.3, 0.0)
		HazoWorldFile.MapType.ISTHMUS:
			var centre: float = 0.2 * sin(a * 2.1 + _phase)
			var half: float = 0.14 + 0.34 * a * a
			return Vector3(clampf((half - absf(b - centre)) * 3.0, -0.6, 0.4), 0.45, 0.0)
		HazoWorldFile.MapType.PENINSULA:
			var main: float = clampf((-0.4 - a) * 2.5, -0.6, 0.4)
			var centre: float = 0.25 * sin(a * 1.7 + _phase)
			var half: float = lerpf(0.26, 0.07, clampf((a + 0.4) / 1.0, 0.0, 1.0))
			var finger: float = minf((half - absf(b - centre)) * 3.0, (0.6 - a) * 2.5)
			return Vector3(maxf(main, clampf(finger, -0.6, 0.4)), 0.45, 0.0)
		HazoWorldFile.MapType.DELTA:
			var q: float = b / 0.5
			var lobe: float = 0.3 * sqrt(maxf(0.0, 1.0 - q * q))
			var land: float = clampf((0.1 + lobe - a) * 2.2, -0.6, 0.4)
			var river: float = 0.05 * sin(a * 3.0 + _phase) + _river.get_noise_2d(x, z) * 0.07
			var d: float = absf(b - river)
			if a > -0.25:
				var spread: float = (a + 0.25) * 0.6
				var w1: float = _river.get_noise_2d(x + 5000.0, z) * 0.05
				var w2: float = _river.get_noise_2d(x - 5000.0, z) * 0.05
				d = minf(d, minf(absf(b - river - spread - w1), absf(b - river + spread - w2)))
			return Vector3(land, 0.4, _river_profile(d * b_metres))
		HazoWorldFile.MapType.RANDOM:
			var t: float = smoothstep(-0.15, 0.15, _selector.get_noise_2d(x, z))
			return _shape_at(_random_a, x, z).lerp(_shape_at(_random_b, x, z), t)
	return Vector3(0.0, 1.0, 0.0)

func _noise_river(x: float, z: float) -> float:
	return _river_profile(absf(_river.get_noise_2d(x, z)) * RIVER_METRES)

func _river_profile(metres_from_centre: float) -> float:
	return 1.0 - smoothstep(RIVER_HALF_WIDTH, RIVER_HALF_WIDTH + RIVER_VALLEY,
			metres_from_centre)

func _carve_river(h: float, carve: float) -> float:
	if carve <= 0.0:
		return h
	return lerpf(h, minf(h, sea_level - RIVER_DEPTH), carve)

func _n01(n: FastNoiseLite, x: float, z: float) -> float:
	return clampf(n.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)

func _biome_height(base: float, w: PackedFloat32Array, x: float, z: float) -> float:
	var h := 0.0
	if w[Biome.GRASSLAND] > WEIGHT_EPSILON:
		h += w[Biome.GRASSLAND] * (base
				+ grassland_curve.sample_baked(_n01(_grass, x, z)) * grassland_amplitude)
	if w[Biome.COASTAL] > WEIGHT_EPSILON:
		h += w[Biome.COASTAL] * (sea_level + 1.0
				+ coastal_curve.sample_baked(_n01(_coast, x, z)) * coastal_amplitude)
	if w[Biome.DESERT] > WEIGHT_EPSILON:
		h += w[Biome.DESERT] * (base * 0.8
				+ desert_curve.sample_baked(_n01(_dune, x, z)) * desert_amplitude)
	if w[Biome.MOUNTAINS] > WEIGHT_EPSILON:
		h += w[Biome.MOUNTAINS] * (base
				+ mountain_curve.sample_baked(_n01(_ridge, x, z)) * mountain_amplitude)

	if base < sea_level:
		var submerged: float = clampf((sea_level - base) / 12.0, 0.0, 1.0)
		h = lerpf(h, base, submerged)
	return h + _detail.get_noise_2d(x, z) * detail_amplitude

func _ice_weight_from(base: float, x: float, z: float) -> float:
	var half: float = map_size.y * 0.5
	var az: float = absf(z)
	if az < half - icelands_depth or base < sea_level:
		return 0.0
	var edge_z: float = signf(z) * (half - 1.0)
	var edge_base: float = base_height(x, edge_z)
	var touches: float = smoothstep(sea_level - 2.0, sea_level + 4.0, edge_base)
	if touches <= 0.0:
		return 0.0
	var band: float = smoothstep(half - icelands_depth,
			half - icelands_depth + icelands_blend, az)
	return touches * band

func _iced(h: float, ice: float, x: float, z: float) -> float:
	if ice <= 0.0:
		return h
	var plain: float = sea_level + icelands_height + _detail.get_noise_2d(x, z) * 0.35
	return lerpf(h, plain, ice)

func _ground(base: float, w: PackedFloat32Array, x: float, z: float, carve: float,
		ice: float, road := Vector4(-1.0, 0.0, 0.0, 0.0)) -> Vector2:
	var h := _carve_river(_biome_height(base, w, x, z), carve)
	var frozen := 0.0
	if carve > 0.0 and h < sea_level + RIVER_ICE_LIFT:
		var cold: float = smoothstep(RIVER_FREEZE_TEMP + 2.0, RIVER_FREEZE_TEMP - 2.0,
				temperature_from(z, sea_level, w))
		if cold > 0.0:
			frozen = cold * smoothstep(sea_level + RIVER_ICE_LIFT, sea_level - 0.3, h)
			h = lerpf(h, sea_level + RIVER_ICE_LIFT, cold)
	h = _iced(h, ice, x, z)
	if road.x < 0.0:
		road = roads.sample(x, z) if roads != null else Vector4.ZERO
	if road.x > 0.0:
		h = lerpf(h, road.y, road.x)
	return Vector2(h, frozen)

func height(x: float, z: float) -> float:
	if flat:
		return sea_level + flat_height
	var br := _base_and_river(x, z)
	var base := br.x
	var w := weights_from(base, x, z)
	return _ground(base, w, x, z, br.y, _ice_weight_from(base, x, z)).x

func coastal_zone(base: float) -> int:
	var above: float = base - sea_level
	if above < shore_top:
		return Zone.COASTAL_SHORE
	if above < coastal_mid_top:
		return Zone.COASTAL_MID
	return Zone.COASTAL_INLAND

func grass_layer(weight: float) -> int:
	if weight < grass_mid_weight:
		return Zone.GRASS_EDGE
	if weight < grass_core_weight:
		return Zone.GRASS_MID
	return Zone.GRASS_CORE

func is_dune_sea(x: float, z: float) -> bool:
	_setup()
	return _dunes.get_noise_2d(x, z) + desert_dunes_bias > 0.0

func zone_for(biome: int, base: float, grass_weight: float,
		x: float, z: float) -> int:
	match biome:
		Biome.COASTAL: return coastal_zone(base)
		Biome.GRASSLAND: return grass_layer(grass_weight)
		Biome.DESERT:
			return Zone.DESERT_DUNES if is_dune_sea(x, z) else Zone.DESERT_NATURAL
		Biome.MOUNTAINS: return Zone.MOUNTAINS
	return Zone.GRASS_EDGE

func height_and_zone(x: float, z: float) -> Vector2:
	var c := column(x, z)
	return Vector2(c.x, c.y)

func column(x: float, z: float, grow := 0.0) -> Vector4:
	if flat:
		return Vector4(sea_level + flat_height, float(Zone.GRASS_CORE), 0.0, 0.0)
	_setup()
	var road := roads.sample(x, z, grow) if roads != null else Vector4.ZERO
	var br := _base_and_river(x, z)
	var base := br.x
	var w := weights_from(base, x, z)
	var ice := _ice_weight_from(base, x, z)
	var g := _ground(base, w, x, z, br.y, ice, road)
	var h := g.x
	if ice > 0.5 or g.y > 0.5:
		return Vector4(h, float(Zone.ICELANDS), road.z, road.w)

	var best := int(w[W_FIRST])
	var fol := best
	var grass_w: float = w[Biome.GRASSLAND]
	if w[W_HYBRID] > 0.5 and _n01(_hybrid_patch, x, z) > HYBRID_PATCH_CUT:
		fol = int(w[W_PARTNER])
		grass_w = w[best]
	var zone := zone_for(fol, base, grass_w, x, z)
	if zone != Zone.COASTAL_SHORE and fol != Biome.MOUNTAINS \
			and temperature_from(z, h, w) < snow_zone_temp:
		match fol:
			Biome.GRASSLAND: zone = Zone.SNOW_GRASS
			Biome.COASTAL: zone = Zone.SNOW_COAST
			Biome.DESERT: zone = Zone.SNOW_DESERT
	return Vector4(h, float(zone), road.z, road.w)

func latitude(z: float) -> float:
	return clampf(absf(z) / (map_size.y * 0.5), 0.0, 1.2)

func temperature_from(z: float, h: float, w: PackedFloat32Array) -> float:
	var lat: float = pow(minf(latitude(z), 1.0), latitude_curve)
	var t: float = lerpf(equator_temp, pole_temp, lat)
	t -= lapse_rate * maxf(h - sea_level, 0.0)
	t += desert_heat * w[Biome.DESERT]
	t -= mountain_cold * w[Biome.MOUNTAINS]
	t = lerpf(t, coast_mild_temp, coast_mildness * w[Biome.COASTAL])
	return t

func temperature(x: float, z: float) -> float:
	var br := _base_and_river(x, z)
	var base := br.x
	var w := weights_from(base, x, z)
	var h := _ground(base, w, x, z, br.y, _ice_weight_from(base, x, z)).x
	return temperature_from(z, h, w)

func snow_cover_for(temp: float) -> float:
	return clampf(inverse_lerp(snow_start_temp, snow_full_temp, temp), 0.0, 1.0)

func aridity(x: float, z: float) -> float:
	_setup()
	return _climate.get_noise_2d(x, z) + desert_bias

func mountainousness(x: float, z: float) -> float:
	_setup()
	return _mountainness.get_noise_2d(x, z) + mountain_bias

const W_HYBRID := 4
const W_FIRST := 5
const W_PARTNER := 6

func weights_from(base: float, x: float, z: float) -> PackedFloat32Array:
	var w := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1.0])
	var above: float = base - sea_level

	var inland: float = smoothstep(0.0, coastal_band, above)
	var coastal: float = 1.0 - inland

	var mnt: float = smoothstep(-region_blend, region_blend, mountainousness(x, z))
	var dry: float = smoothstep(-region_blend, region_blend, aridity(x, z))

	if coastal > 0.0:
		var brk: float = smoothstep(-0.06, 0.06, _coast_break.get_noise_2d(x, z) - coast_break_bias)
		brk *= 1.0 - dry * (1.0 - mnt)
		coastal *= 1.0 - brk
		inland = 1.0 - coastal

	w[Biome.COASTAL] = coastal
	w[Biome.MOUNTAINS] = inland * mnt
	w[Biome.DESERT] = inland * (1.0 - mnt) * dry
	w[Biome.GRASSLAND] = inland * (1.0 - mnt) * (1.0 - dry)

	var total: float = w[0] + w[1] + w[2] + w[3]
	if total > 0.0001:
		for i in BIOME_COUNT:
			w[i] /= total
	else:
		w[Biome.GRASSLAND] = 1.0

	var first := _dominant(w)
	w[W_FIRST] = first
	var k := hybrid_at(x, z) if above > -12.0 else 0.0
	if k > 0.0:
		var b := hybrid_partner(first, x, z)
		var take := hybrid_mix * k
		for i in BIOME_COUNT:
			w[i] *= 1.0 - take
		w[b] += take
		w[W_HYBRID] = k
		w[W_PARTNER] = b
	return w

static func _dominant(w: PackedFloat32Array) -> int:
	var best := 0
	for i in range(1, BIOME_COUNT):
		if w[i] > w[best]:
			best = i
	return best

func hybrid_at(x: float, z: float) -> float:
	_setup()
	return smoothstep(-0.05, 0.05, _hybrid.get_noise_2d(x, z) - hybrid_bias)

func hybrid_partner(first: int, x: float, z: float) -> int:
	_setup()
	var pick: int = posmod(floori(_partner.get_noise_2d(x, z) * 6.0), BIOME_COUNT - 1)
	return pick if pick < first else pick + 1

func weights(x: float, z: float) -> PackedFloat32Array:
	if flat:
		var w := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, float(Biome.GRASSLAND), -1.0])
		w[Biome.GRASSLAND] = 1.0
		return w
	return weights_from(base_height(x, z), x, z)

func biome_at(x: float, z: float) -> Biome:
	var w := weights(x, z)
	var best := 0
	for i in range(1, BIOME_COUNT):
		if w[i] > w[best]:
			best = i
	return best as Biome

func is_underwater(x: float, z: float) -> bool:
	return height(x, z) < sea_level

func cave_profile(zone: int) -> Vector3:
	match zone:
		Zone.MOUNTAINS:
			return Vector3(1.45, 1.35, 0.55)
		Zone.DESERT_DUNES, Zone.DESERT_NATURAL:
			return Vector3(1.15, 1.20, 3.00)
		Zone.COASTAL_MID, Zone.COASTAL_INLAND:
			return Vector3(0.70, 0.90, 2.20)
		Zone.COASTAL_SHORE:
			return Vector3(0.0, 1.0, 1.0)
		Zone.ICELANDS:
			return Vector3(0.0, 1.0, 1.0)
		Zone.SNOW_DESERT:
			return Vector3(1.15, 1.20, 3.00)
		Zone.SNOW_COAST:
			return Vector3(0.70, 0.90, 2.20)
	return Vector3(1.0, 1.0, 1.0)

func has_entrance(x: float, z: float) -> bool:
	if _entrance.get_noise_2d(x, z) * 0.5 + 0.5 <= entrance_threshold:
		return false
	return not on_road(x, z, 0.05)

func on_road(x: float, z: float, at_least := 0.5) -> bool:
	return roads != null and roads.sample(x, z).x > at_least

func cave_depth(x: float, z: float) -> float:
	var t := clampf(_cave_depth.get_noise_2d(x, z) * 0.75 + 0.5, 0.0, 1.0)
	return lerpf(cave_depth_min, cave_depth_max, t)

func floor_at(x: float, z: float, surface_h: float) -> float:
	return minf(cave_floor, surface_h - cave_depth(x, z))

func deepest_floor(min_h: float) -> float:
	return minf(cave_floor, min_h - cave_depth_max)

func cave_sdf(x: float, y: float, z: float, surface_h: float,
		profile: Vector3, entrance: bool, floor_y: float = NAN) -> float:
	var radius: float = cave_radius * profile.x
	var bottom: float = cave_floor if is_nan(floor_y) else floor_y
	if radius <= 0.0 or y < bottom:
		return -100.0
	var squash: float = cave_squash * profile.z
	var scale: float = 1.0 / maxf(profile.y, 0.001)

	var sx: float = x * scale
	var sy: float = y * squash * scale
	var sz: float = z * scale
	var a: float = _cave_a.get_noise_3d(sx, sy, sz)
	var b: float = _cave_b.get_noise_3d(sx, sy, sz)
	var v: float = (radius - sqrt(a * a + b * b)) * cave_gain * profile.y

	if v > 0.0:
		var depth: float = surface_h - y
		if not entrance and depth < cave_roof_depth:
			v *= clampf(depth / cave_roof_depth, 0.0, 1.0)
		var above_floor: float = y - bottom
		if above_floor < 12.0:
			v *= clampf(above_floor / 12.0, 0.0, 1.0)
	return v

func cave_mouth(x: float, z: float, surface_h: float, profile: Vector3) -> bool:
	if not caves_enabled or profile.x <= 0.0 or not has_entrance(x, z):
		return false
	for d in [0.5, 2.5, 5.0]:
		if cave_sdf(x, surface_h - d, z, surface_h, profile, true) > -2.5:
			return true
	return false

func cave_mouth_patch(x: float, z: float, step: float, hs: PackedFloat32Array,
		zs: PackedByteArray) -> bool:
	if not caves_enabled:
		return false
	var profs: Array[Vector3] = []
	var seen := 0
	for k in 9:
		var bit := 1 << int(zs[k])
		if seen & bit:
			continue
		seen |= bit
		var prof := cave_profile(int(zs[k]))
		if prof.x > 0.0:
			profs.append(prof)
	if profs.is_empty():
		return false
	var half := step * 0.5
	for iz in 3:
		for ix in 3:
			var sx: float = x + float(ix - 1) * half
			var sz: float = z + float(iz - 1) * half
			if not has_entrance(sx, sz):
				continue
			var u0 := 0 if ix == 0 else 1
			var v0 := 0 if iz == 0 else 1
			var fu := 0.0 if ix == 1 else 0.5
			var fv := 0.0 if iz == 1 else 0.5
			if ix == 1:
				u0 = 1
			if iz == 1:
				v0 = 1
			var h: float
			if fu == 0.0 and fv == 0.0:
				h = hs[4]
			else:
				var u1 := mini(u0 + 1, 2)
				var v1 := mini(v0 + 1, 2)
				h = lerpf(lerpf(hs[v0 * 3 + u0], hs[v0 * 3 + u1], fu),
						lerpf(hs[v1 * 3 + u0], hs[v1 * 3 + u1], fu), fv)
			for prof in profs:
				if cave_sdf(sx, h - 0.5, sz, h, prof, true) > CAVE_MOUTH_MARGIN \
						or cave_sdf(sx, h - 3.0, sz, h, prof, true) > CAVE_MOUTH_MARGIN:
					return true
	return false

const CAVE_MOUTH_MARGIN := -1.5

func map_extent() -> Vector2:
	return map_size * 0.5 + Vector2.ONE * border_falloff

func bake_climate_map(resolution: int = 512) -> Image:
	_setup()
	var ext := map_extent()
	var h_res := resolution
	var v_res := int(round(float(resolution) * (ext.y / ext.x)))
	var img := Image.create_empty(h_res, v_res, false, Image.FORMAT_RGBA8)
	for py in v_res:
		var z: float = -ext.y + (float(py) + 0.5) * (ext.y * 2.0 / v_res)
		for px in h_res:
			var x: float = -ext.x + (float(px) + 0.5) * (ext.x * 2.0 / h_res)
			var br := _base_and_river(x, z)
			var base := br.x
			var w := weights_from(base, x, z)
			var ice := _ice_weight_from(base, x, z)
			var g := _ground(base, w, x, z, br.y, ice)
			var h := g.x
			ice = maxf(ice, g.y)
			var temp := temperature_from(z, h, w)
			var snow: float = snow_cover_for(temp) * (1.0 - ice)
			if h < sea_level:
				snow = 0.0
			img.set_pixel(px, py, Color(snow, ice, clampf((temp + 40.0) / 80.0, 0.0, 1.0), 1.0))
	return img

const DRY_ABOVE := 4.0

func water_at(x: float, z: float) -> bool:
	return height(x, z) < sea_level + DRY_ABOVE

func in_sea(at: Vector3) -> bool:
	var h := height(at.x, at.z)
	return h < sea_level + DRY_ABOVE and at.y > h - DRY_ABOVE

func bake_land_map(resolution: int = 256) -> Image:
	_setup()
	var ext := map_extent()
	var w := resolution
	var v_res := int(round(float(resolution) * (ext.y / ext.x)))
	var raw := PackedFloat32Array()
	raw.resize(w * v_res)
	for py in v_res:
		var z: float = -ext.y + (float(py) + 0.5) * (ext.y * 2.0 / v_res)
		for px in w:
			var x: float = -ext.x + (float(px) + 0.5) * (ext.x * 2.0 / w)
			raw[py * w + px] = height(x, z) - sea_level
	var low := PackedFloat32Array()
	low.resize(raw.size())
	for py in v_res:
		for px in w:
			var m := raw[py * w + px]
			for dy in range(maxi(py - 1, 0), mini(py + 2, v_res)):
				for dx in range(maxi(px - 1, 0), mini(px + 2, w)):
					m = minf(m, raw[dy * w + dx])
			low[py * w + px] = m
	return Image.create_from_data(w, v_res, false, Image.FORMAT_RF, low.to_byte_array())

func bake_biome_map(resolution: int = 512) -> Image:
	_setup()
	var ext := map_extent()
	var h_res := resolution
	var v_res := int(round(float(resolution) * (ext.y / ext.x)))
	var img := Image.create_empty(h_res, v_res, false, Image.FORMAT_RGBA8)
	for py in v_res:
		var z: float = -ext.y + (float(py) + 0.5) * (ext.y * 2.0 / v_res)
		for px in h_res:
			var x: float = -ext.x + (float(px) + 0.5) * (ext.x * 2.0 / h_res)
			var w := weights(x, z)
			var k: float = w[W_HYBRID]
			if k > 0.0:
				var fol := int(w[W_PARTNER]) \
						if _n01(_hybrid_patch, x, z) > HYBRID_PATCH_CUT else int(w[W_FIRST])
				var take := k * (1.0 - hybrid_mix)
				for i in BIOME_COUNT:
					w[i] *= 1.0 - take
				w[fol] += take
			img.set_pixel(px, py, Color(w[0], w[1], w[2], w[3]))
	return img
