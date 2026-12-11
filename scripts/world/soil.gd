class_name HazoSoil
extends RefCounted

enum { GRASS, DIRT, SAND, GRAVEL, TERRACOTTA, STONE, ICE }
const NAMES := ["grass", "dirt", "sand", "gravel", "terracotta", "stone", "ice"]

const TOP_DEPTH := 2.2
const SUB_DEPTH := 5.0
const TERRACOTTA_DEPTH := 10.0

const PATCH := 3.2
const SEED := 3
const COAST_PATCH := 1.8
const COAST_CLUSTER := 14.0
const CLUSTER_SEED := 4
const CLUSTER_FROM := 0.40
const CLUSTER_TO := 0.65
const COAST_DIRT_BELOW := 0.258
const COAST_SAND_ABOVE := 0.627
const GRASS_DIRT_ABOVE := 0.742
const MOUNT_SOIL_ABOVE := 0.662
const MOUNT_GRASS_ABOVE := 0.765

const HITS := {
	"hoe": {GRASS: 3, DIRT: 2, SAND: 1, GRAVEL: 5, TERRACOTTA: 6, STONE: 0, ICE: 0},
	"pick": {GRASS: 5, DIRT: 5, SAND: 4, GRAVEL: 4, TERRACOTTA: 3, STONE: 3, ICE: 2},
	"mini_pick": {GRASS: 7, DIRT: 7, SAND: 6, GRAVEL: 6, TERRACOTTA: 5, STONE: 5, ICE: 4},
	"shovel": {GRASS: 2, DIRT: 1, SAND: 1, GRAVEL: 2, TERRACOTTA: 3, STONE: 0, ICE: 3},
	"jackhammer": {GRASS: 2, DIRT: 2, SAND: 2, GRAVEL: 1, TERRACOTTA: 1, STONE: 1, ICE: 1},
}

const BITE := 0.9

static func patch(x: float, z: float) -> float:
	return HazoOre.noise(Vector3(x / PATCH, 0.0, z / PATCH), SEED)

static func coast_patch(x: float, z: float) -> float:
	var n := HazoOre.noise(Vector3(x / COAST_PATCH, 0.0, z / COAST_PATCH), SEED)
	var c := smoothstep(CLUSTER_FROM, CLUSTER_TO,
			HazoOre.noise(Vector3(x / COAST_CLUSTER, 0.0, z / COAST_CLUSTER), CLUSTER_SEED))
	return 0.5 + (n - 0.5) * c

static func top(family: int, x: float, z: float) -> int:
	match family:
		HazoBiomes.Biome.COASTAL:
			var n := coast_patch(x, z)
			if n < COAST_DIRT_BELOW:
				return DIRT
			return SAND if n > COAST_SAND_ABOVE else GRAVEL
		HazoBiomes.Biome.GRASSLAND:
			return DIRT if patch(x, z) > GRASS_DIRT_ABOVE else GRASS
		HazoBiomes.Biome.DESERT:
			return SAND
		HazoBiomes.Biome.MOUNTAINS:
			var n := patch(x, z)
			if n > MOUNT_GRASS_ABOVE:
				return GRASS
			return DIRT if n > MOUNT_SOIL_ABOVE else STONE
	return STONE

static func family(zone: int) -> int:
	match zone:
		HazoBiomes.Zone.GRASS_EDGE, HazoBiomes.Zone.GRASS_MID, HazoBiomes.Zone.GRASS_CORE, \
				HazoBiomes.Zone.SNOW_GRASS:
			return HazoBiomes.Biome.GRASSLAND
		HazoBiomes.Zone.COASTAL_SHORE, HazoBiomes.Zone.COASTAL_MID, \
				HazoBiomes.Zone.COASTAL_INLAND, HazoBiomes.Zone.SNOW_COAST:
			return HazoBiomes.Biome.COASTAL
		HazoBiomes.Zone.DESERT_NATURAL, HazoBiomes.Zone.DESERT_DUNES, HazoBiomes.Zone.SNOW_DESERT:
			return HazoBiomes.Biome.DESERT
		HazoBiomes.Zone.MOUNTAINS:
			return HazoBiomes.Biome.MOUNTAINS
		HazoBiomes.Zone.ICELANDS:
			return -1
	return -2

static func material_at(biomes: HazoBiomes, at: Vector3) -> int:
	var hz: Vector2 = biomes.height_and_zone(at.x, at.z)
	var depth := hz.x - at.y
	var fam := family(int(hz.y))
	if fam == -1:
		return ICE if depth < SUB_DEPTH else STONE
	if fam == -2:
		return STONE
	if depth < TOP_DEPTH:
		return top(fam, at.x, at.z)
	if depth < SUB_DEPTH:
		match fam:
			HazoBiomes.Biome.DESERT:
				return SAND
			HazoBiomes.Biome.MOUNTAINS:
				return STONE
		return DIRT
	if fam == HazoBiomes.Biome.DESERT and depth < TERRACOTTA_DEPTH:
		return TERRACOTTA
	return STONE

static func drops(mat: int, rng: RandomNumberGenerator) -> Array:
	match mat:
		GRASS, DIRT:
			return [[&"dirt", 2]]
		SAND:
			return [[&"sand", 2]]
		STONE:
			return [[&"stone", 2]]
		TERRACOTTA:
			return [[&"terracotta", 2]]
		GRAVEL:
			var out := [[&"pebble", 1 + rng.randi() % 2]]
			if rng.randf() < 0.3:
				out.append([&"flint", 1])
			return out
	return []

static func fx(mat: int) -> String:
	return "soil_" + NAMES[mat]
