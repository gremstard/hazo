extends Node3D
@onready var sun = $DirectionalLight3D
var day_length_seconds = 200
var _noise := FastNoiseLite.new()
var characters: Array[String] = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", " ", "!", "@", "#", "$", "%", "^", "&", "*", "(", ")", "-", "_", "=", "+", "[", "]", "{", "}", "\\", "|", ";", ":", "'", "\"", ",", ".", "<", ">", "/", "?", "`", "~"]
func stringtoint(smi: String) -> String:
	var output: String = ""
	for z in smi:
		var code: int = characters.find(z) + 1
		output += "%02d" % code
	return output

func intostr(smi: String) -> String:
	var output: String = ""
	var x: int = 0
	while x < smi.length():
		var code: int = int(smi.substr(x, 2))
		if code > 0 and code <= characters.size():
			output += characters[code - 1]
		x += 2
	return output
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
var britata = 0.0
func makeimg():
	britata = 0.0
	var imga = Image.create_empty(worldWidth, worldWidth, false, Image.FORMAT_RGB8)
	for x in range(worldWidth):
		for y in range(worldWidth):
			for z in range(worldHeight):
				britata += worldArray[x][y][z]
			britata = britata / worldHeight
			imga.set_pixel(x, y, Color(britata, britata, britata))
			britata = 0.0
	return(imga)
var worldWidth = 100
var worldHeight = 20
var worldArray = ar3d(worldWidth, worldWidth, worldHeight)
var seedle = 0111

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
	var img = makeimg()
	var path = "res://" + "seeded-" + str(seedle) + ".png"
	img.save_png(path)
	var encodee: String = "Halo!"
	var encoded: String = stringtoint(encodee)

func _process(delta: float) -> void:
	sun.rotation.x += (TAU / day_length_seconds) * delta
