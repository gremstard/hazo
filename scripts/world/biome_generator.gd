class_name HazoBiomeGenerator
extends VoxelGeneratorScript

const CHANNEL := VoxelBuffer.CHANNEL_SDF
const INDEX_CHANNEL := VoxelBuffer.CHANNEL_INDICES
const WEIGHT_CHANNEL := VoxelBuffer.CHANNEL_WEIGHTS
const FULL_WEIGHT_SLOT0 := 15
const TEXTURE_INDEX_OFFSET := 1
const VEGETATION_LOD := 2
const SUBSOIL_INDEX := 15

@export var biomes: HazoBiomes:
	set(v):
		biomes = v
		if biomes != null:
			biomes.ensure_ready()
		clear_cache()

static var _column_cache := {}
static var _cache_mutex := Mutex.new()
const CACHE_LIMIT := 8192

@export var sdf_margin_voxels: float = 2.0

func _get_used_channels_mask() -> int:
	return (1 << CHANNEL) | (1 << INDEX_CHANNEL) | (1 << WEIGHT_CHANNEL)

func _generate_block(out_buffer: VoxelBuffer, origin_in_voxels: Vector3i, lod: int) -> void:
	if biomes == null:
		out_buffer.fill_f(1.0, CHANNEL)
		return

	var size: Vector3i = out_buffer.get_size()
	var step: int = 1 << lod
	var stepf := float(step)
	var pad := size.x + 2
	var pad_z := size.z + 2

	var column := _column_for(origin_in_voxels, size, step, pad, pad_z)
	var heights: PackedFloat32Array = column["heights"]
	var biome_ids: PackedByteArray = column["biomes"]
	var paints: PackedByteArray = column["paint"]
	var min_h: float = column["min"]
	var max_h: float = column["max"]

	var margin: float = sdf_margin_voxels * stepf
	var block_bottom: float = float(origin_in_voxels.y)
	var block_top: float = float(origin_in_voxels.y + size.y * step)

	if block_bottom > max_h + margin:
		out_buffer.fill_f(1.0, CHANNEL)
		return
	var caves: bool = biomes.caves_enabled and not biomes.flat \
			and block_top > biomes.deepest_floor(min_h) and lod <= biomes.cave_max_lod
	if block_top < min_h - margin and not caves:
		out_buffer.fill_f(-1.0, CHANNEL)
		_fill_biome_indices(out_buffer, size, biome_ids, paints, heights, origin_in_voxels,
				step, pad, false)
		return

	_fill_biome_indices(out_buffer, size, biome_ids, paints, heights, origin_in_voxels,
			step, pad, caves)

	var inv_margin: float = 1.0 / margin
	for cz in size.z:
		for cx in size.x:
			var idx: int = (cz + 1) * pad + (cx + 1)
			var h: float = heights[idx]

			var dx: float = (heights[idx + 1] - heights[idx - 1]) / (2.0 * stepf)
			var dz: float = (heights[idx + pad] - heights[idx - pad]) / (2.0 * stepf)
			var slope_scale: float = 1.0 / sqrt(1.0 + dx * dx + dz * dz)

			var profile := Vector3.ONE
			var entrance := false
			var column_caves := caves
			if column_caves:
				var zone: int = int(biome_ids[cz * size.x + cx])
				profile = biomes.cave_profile(zone)
				if profile.x <= 0.0:
					column_caves = false
				else:
					entrance = biomes.has_entrance(wx_of(origin_in_voxels, cx, step),
							wz_of(origin_in_voxels, cz, step))
			var col_floor: float = biomes.cave_floor
			if column_caves:
				col_floor = biomes.floor_at(wx_of(origin_in_voxels, cx, step),
						wz_of(origin_in_voxels, cz, step), h)
				if block_top <= col_floor:
					column_caves = false

			for cy in size.y:
				var wy: float = float(origin_in_voxels.y + cy * step)
				var sdf: float = clampf((wy - h) * slope_scale * inv_margin,
						-1.0, 1.0)
				if column_caves and sdf < 0.0 and wy > col_floor:
					var air: float = biomes.cave_sdf(
							wx_of(origin_in_voxels, cx, step), wy,
							wz_of(origin_in_voxels, cz, step),
							h, profile, entrance, col_floor)
					sdf = maxf(sdf, clampf(air * inv_margin, -1.0, 1.0))
				out_buffer.set_voxel_f(sdf, cx, cy, cz, CHANNEL)

func wx_of(origin: Vector3i, cx: int, step: int) -> float:
	return float(origin.x + cx * step)

func wz_of(origin: Vector3i, cz: int, step: int) -> float:
	return float(origin.z + cz * step)

func _column_for(origin: Vector3i, size: Vector3i, step: int,
		pad: int, pad_z: int) -> Dictionary:
	var key := Vector4i(origin.x, origin.z, step, size.x * 1024 + size.z)
	_cache_mutex.lock()
	var cached = _column_cache.get(key)
	_cache_mutex.unlock()
	if cached != null:
		return cached

	var heights := PackedFloat32Array()
	heights.resize(pad * pad_z)
	var biome_ids := PackedByteArray()
	biome_ids.resize(size.x * size.z)
	var paints := PackedByteArray()
	paints.resize(size.x * size.z)
	var grow := float(step) * 0.5 if step > 1 else 0.0
	var veg := step == 1 << VEGETATION_LOD and not biomes.flat and biomes.caves_enabled
	var zones_pad := PackedByteArray()
	if veg:
		zones_pad.resize(pad * pad_z)
	var min_h := INF
	var max_h := -INF

	for pz in pad_z:
		var wz: float = float(origin.z + (pz - 1) * step)
		for px in pad:
			var wx: float = float(origin.x + (px - 1) * step)
			var hb: Vector4 = biomes.column(wx, wz, grow)
			heights[pz * pad + px] = hb.x
			if veg:
				zones_pad[pz * pad + px] = int(hb.y)
			var inside: bool = px > 0 and px <= size.x and pz > 0 and pz <= size.z
			if inside:
				var amount := clampi(int(round(hb.w * 15.0)), 0, 15)
				if amount > 0:
					paints[(pz - 1) * size.x + (px - 1)] = (int(hb.z) << 4) | amount
				biome_ids[(pz - 1) * size.x + (px - 1)] = int(hb.y)
				min_h = minf(min_h, hb.x)
				max_h = maxf(max_h, hb.x)

	if veg:
		var hs := PackedFloat32Array()
		hs.resize(9)
		var zs := PackedByteArray()
		zs.resize(9)
		for pz in range(1, size.z + 1):
			for px in range(1, size.x + 1):
				for k in 9:
					var i := (pz + k / 3 - 1) * pad + (px + k % 3 - 1)
					hs[k] = heights[i]
					zs[k] = zones_pad[i]
				if biomes.cave_mouth_patch(float(origin.x + (px - 1) * step),
						float(origin.z + (pz - 1) * step), float(step), hs, zs):
					biome_ids[(pz - 1) * size.x + (px - 1)] = HazoBiomes.Zone.UNDERGROUND

	var entry := {"heights": heights, "biomes": biome_ids, "paint": paints,
			"min": min_h, "max": max_h}
	_cache_mutex.lock()
	if _column_cache.size() > CACHE_LIMIT:
		_column_cache.clear()
	_column_cache[key] = entry
	_cache_mutex.unlock()
	return entry

static func clear_cache() -> void:
	_cache_mutex.lock()
	_column_cache.clear()
	_cache_mutex.unlock()

func _fill_biome_indices(out_buffer: VoxelBuffer, size: Vector3i,
		biome_ids: PackedByteArray, paints: PackedByteArray, heights: PackedFloat32Array,
		origin: Vector3i, step: int, pad: int, _caves: bool) -> void:
	var stepf := float(step)
	var under_index: int = HazoBiomes.Zone.UNDERGROUND + TEXTURE_INDEX_OFFSET
	for cz in size.z:
		for cx in size.x:
			var idx: int = (cz + 1) * pad + (cx + 1)
			var dx: float = (heights[idx + 1] - heights[idx - 1]) / (2.0 * stepf)
			var dz: float = (heights[idx + pad] - heights[idx - pad]) / (2.0 * stepf)
			var slope: float = sqrt(1.0 + dx * dx + dz * dz)
			var top_depth: float = maxf(HazoSoil.TOP_DEPTH, 1.5 * stepf) * slope
			var rock_depth: float = maxf(HazoSoil.SUB_DEPTH * slope, top_depth + stepf)
			var h: float = heights[idx]
			var top := clampi(ceili((h - top_depth - float(origin.y)) / stepf), 0, size.y)
			var rock := clampi(ceili((h - rock_depth - float(origin.y)) / stepf), 0, size.y)
			if rock > 0:
				out_buffer.fill_area(under_index, Vector3i(cx, 0, cz),
						Vector3i(cx + 1, rock, cz + 1), INDEX_CHANNEL)
			if top > rock:
				out_buffer.fill_area(SUBSOIL_INDEX, Vector3i(cx, rock, cz),
						Vector3i(cx + 1, top, cz + 1), INDEX_CHANNEL)
			var zone_index: int = int(biome_ids[cz * size.x + cx]) + TEXTURE_INDEX_OFFSET
			var paint: int = paints[cz * size.x + cx]
			if paint == 0:
				if top < size.y:
					out_buffer.fill_area(zone_index, Vector3i(cx, top, cz),
							Vector3i(cx + 1, size.y, cz + 1), INDEX_CHANNEL)
				out_buffer.fill_area(FULL_WEIGHT_SLOT0, Vector3i(cx, 0, cz),
						Vector3i(cx + 1, size.y, cz + 1), WEIGHT_CHANNEL)
				continue
			var amount: int = paint & 15
			if top < size.y:
				out_buffer.fill_area(SUBSOIL_INDEX | (zone_index << 4), Vector3i(cx, top, cz),
						Vector3i(cx + 1, size.y, cz + 1), INDEX_CHANNEL)
			if top > 0:
				out_buffer.fill_area(FULL_WEIGHT_SLOT0, Vector3i(cx, 0, cz),
						Vector3i(cx + 1, top, cz + 1), WEIGHT_CHANNEL)
			if top < size.y:
				out_buffer.fill_area(amount | ((15 - amount) << 4), Vector3i(cx, top, cz),
						Vector3i(cx + 1, size.y, cz + 1), WEIGHT_CHANNEL)
