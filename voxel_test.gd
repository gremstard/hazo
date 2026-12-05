extends Node3D
var worldWidth = 100
var worldHeight = 20
var worldArray = ar3d(worldWidth, worldWidth, worldHeight)
var seedle = 0111
var britata = 0.0
var _noise := FastNoiseLite.new()
func nos(x: float, y: float, min_val: float, max_val: float, seed_val: int) -> float:
	_noise.seed = seed_val
	var raw: float = _noise.get_noise_2d(x, y)
	var brightness: float = (raw + 1.0) * 0.5
	return lerp(min_val, max_val, brightness)

func ar3d(width: int, height: int, depth: int, default_value = 0) -> Array:
	var grid: Array = []
	for x in range(width):
		grid.append([])
		for y in range(height):
			grid[x].append([])
			for z in range(depth):
				grid[x][y].append(default_value)
	return grid

func _ready() -> void:
	for x in range(worldWidth):
		for y in range(worldWidth):
			var z = nos(x, y, 0, worldHeight-1, seedle)
			worldArray[x][y][z] = 1
			var tz = z
			while(z >= 0):
				tz -= 1
				worldArray[x][y][tz] = 1
				z -= 1
	for x in range(worldWidth):
		for y in range(worldWidth):
				pass
	
func _process(_delta: float) -> void:
	pass
