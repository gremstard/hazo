class_name HazoRoads
extends RefCounted

enum Paint { NONE, PAVED, DIRT }

enum Tier { MINI, SMALL, MEDIUM, LARGE }
const TIERS := {
	Tier.MINI: {"name": "Mini", "radius": 7.0, "shoulder": 6.0, "margin": 0.0, "raiders": [0, 1],
		"specific": 0.0, "pollution": 0.0, "loot": [2, 3], "events": false},
	Tier.SMALL: {"name": "Small", "radius": 13.0, "shoulder": 10.0, "margin": 0.0, "raiders": [0, 5],
		"specific": 0.25, "pollution": 0.0, "loot": [4, 6], "events": false},
	Tier.MEDIUM: {"name": "Medium", "radius": 20.0, "shoulder": 22.0, "margin": 40.0, "raiders": [4, 20],
		"specific": 0.5, "pollution": 0.35, "loot": [8, 12], "events": false},
	Tier.LARGE: {"name": "Large", "radius": 40.0, "shoulder": 22.0, "margin": 80.0, "raiders": [15, 30],
		"specific": 0.75, "pollution": 1.0, "loot": [14, 20], "events": true},
}
const SMALL_STEP := 240.0
const SMALL_CHANCE := 0.7
const SMALL_SPACING := 150.0
const MINI_PER_LARGE := 4
const MINI_SPACING := 160.0
const MINI_ROAD_GAP := 45.0

const CELL := 24.0
const EDGE_MARGIN := 120.0
const PAVED_HALF := 4.0
const DIRT_HALF := 1.6
const PAVED_SHOULDER := 9.0
const DIRT_SHOULDER := 4.0
const PAINT_EDGE := 0.8
const PAVED_BED_OUTSET := 0.6
const MAP_METRES := 2.0
const MAP_RAMP := 6.0
const GRADED_FADE := 3.0
const MAX_GRADE := 0.12
const MAJOR_RADIUS := 40.0
const MINOR_RADIUS := 20.0
const PAD_SHOULDER := 22.0
const MAJOR_SPACING := 620.0
const MINOR_SPACING := 300.0
const MAJOR_PER_AREA := 0.6e6
const MAJOR_MIN := 3
const MAJOR_MAX := 14
const MAJOR_LAND_MIN := 0.35e6
const MINOR_PER_MAJOR := 1.5
const INDEX_CELL := 32.0
const RESAMPLE := 6.0

var sites: Array = []
var routes: Array = []

var _ax := PackedFloat32Array()
var _az := PackedFloat32Array()
var _bx := PackedFloat32Array()
var _bz := PackedFloat32Array()
var _ha := PackedFloat32Array()
var _hb := PackedFloat32Array()
var _half := PackedFloat32Array()
var _shoulder := PackedFloat32Array()
var _paint := PackedInt32Array()
var _bare_pad := {}
var _bare_tiers := {}
var _cells: Array[PackedInt32Array] = []
var _cols := 0
var _rows := 0
var _origin := Vector2.ZERO

func sample(x: float, z: float, grow := 0.0) -> Vector4:
	var c := int((x - _origin.x) / INDEX_CELL)
	var r := int((z - _origin.y) / INDEX_CELL)
	if c < 0 or r < 0 or c >= _cols or r >= _rows:
		return Vector4.ZERO
	var ids := _cells[r * _cols + c]
	if ids.is_empty():
		return Vector4.ZERO
	var best_w := 0.0
	var sum_w := 0.0
	var sum_h := 0.0
	var paint := 0
	var paint_w := 0.0
	for i in ids:
		var ax := _ax[i]
		var az := _az[i]
		var dx := _bx[i] - ax
		var dz := _bz[i] - az
		var len2 := dx * dx + dz * dz
		var t := 0.0
		var over := 0.0
		if len2 > 0.0001:
			var u := ((x - ax) * dx + (z - az) * dz) / len2
			t = clampf(u, 0.0, 1.0)
			over = absf(u - t) * sqrt(len2)
		var px := x - (ax + dx * t)
		var pz := z - (az + dz * t)
		var d := sqrt(px * px + pz * pz)
		var half := _half[i]
		var reach := half + _shoulder[i]
		if d >= reach:
			continue
		var w := 1.0 - smoothstep(half, reach, d)
		best_w = maxf(best_w, w)
		var w2 := w * w
		var w8 := w2 * w2 * w2 * w2 * maxf(1.0 - smoothstep(0.0, 1.0, over), 0.001)
		sum_w += w8
		sum_h += w8 * lerpf(_ha[i], _hb[i], t)
		var p := _paint[i]
		if p != Paint.NONE:
			var edge := half + grow + (PAVED_BED_OUTSET if p == Paint.PAVED else 0.0)
			var pw := 1.0 - smoothstep(edge - PAINT_EDGE, edge + PAINT_EDGE, d)
			if pw > 0.0 and (pw > paint_w + 0.001 or (p == Paint.PAVED and pw >= paint_w - 0.001)):
				paint_w = pw
				paint = p
	return Vector4(best_w, sum_h / sum_w if sum_w > 0.0 else 0.0, paint, paint_w)

func nearest_road(x: float, z: float) -> Vector4:
	var best := Vector4(x, 0.0, z, INF)
	for i in _ax.size():
		if _paint[i] == Paint.NONE or _bare_pad.has(i):
			continue
		var a := Vector2(_ax[i], _az[i])
		var b := Vector2(_bx[i], _bz[i])
		var p := Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b)
		var d := p.distance_to(Vector2(x, z))
		if d < best.w:
			var t := 0.0 if a.distance_squared_to(b) < 0.0001 else a.distance_to(p) / a.distance_to(b)
			best = Vector4(p.x, lerpf(_ha[i], _hb[i], t), p.y, d)
	return best

func bake_map(extent: Vector2) -> Image:
	var w := int(ceil(extent.x * 2.0 / MAP_METRES))
	var h := int(ceil(extent.y * 2.0 / MAP_METRES))
	var px_bytes := PackedByteArray()
	px_bytes.resize(w * h * 4)
	for i in _ax.size():
		var a := Vector2(_ax[i], _az[i])
		var b := Vector2(_bx[i], _bz[i])
		var paved := _paint[i] == Paint.PAVED
		var graded := _half[i] + _shoulder[i]
		var reach := maxf(graded + GRADED_FADE, _half[i] + MAP_RAMP) + MAP_METRES
		var lo := (a.min(b) - Vector2.ONE * reach + extent) / MAP_METRES
		var hi := (a.max(b) + Vector2.ONE * reach + extent) / MAP_METRES
		for py in range(maxi(0, int(lo.y)), mini(h, int(hi.y) + 1)):
			for px in range(maxi(0, int(lo.x)), mini(w, int(hi.x) + 1)):
				var p := Vector2((px + 0.5) * MAP_METRES, (py + 0.5) * MAP_METRES) - extent
				var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
				var o := (py * w + px) * 4
				if paved:
					var r := int(clampf(0.5 + (_half[i] - d) / MAP_RAMP * 0.5, 0.0, 1.0) * 255.0)
					px_bytes[o] = maxi(px_bytes[o], r)
				var g := int(clampf((graded + GRADED_FADE - d) / GRADED_FADE, 0.0, 1.0) * 255.0)
				px_bytes[o + 1] = maxi(px_bytes[o + 1], g)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px_bytes)

static func build(b: HazoBiomes) -> HazoRoads:
	var net := HazoRoads.new()
	var t0 := Time.get_ticks_msec()
	net._bare_tiers = HazoMonumentSites.tiers()
	var g := _Grid.new(b)
	net._place_sites(b, g)
	net._connect(b, g)
	net._index()
	net._place_small(b)
	net._place_mini(b, g)
	net._index()
	print_verbose("HazoRoads: %d sites, %d routes in %d ms" % [net.sites.size(), net.routes.size(),
			Time.get_ticks_msec() - t0])
	return net

class _Grid:
	var cols := 0
	var rows := 0
	var origin := Vector2.ZERO
	var h := PackedFloat32Array()
	var solid := PackedByteArray()
	var road := PackedByteArray()
	var astar := AStarGrid2D.new()
	var land_cells := 0
	var land := PackedInt32Array()
	var land_size := PackedInt32Array()

	func _init(b: HazoBiomes) -> void:
		var half := b.map_size * 0.5 - Vector2.ONE * EDGE_MARGIN
		origin = -half
		cols = int(half.x * 2.0 / CELL)
		rows = int(half.y * 2.0 / CELL)
		h.resize(cols * rows)
		solid.resize(cols * rows)
		road.resize(cols * rows)
		var river := PackedByteArray()
		river.resize(cols * rows)
		for r in rows:
			for c in cols:
				var p := centre(c, r)
				var i := r * cols + c
				h[i] = b.height(p.x, p.y)
				var wet := h[i] < b.sea_level + 0.8
				river[i] = 1 if wet and b._base_and_river(p.x, p.y).y > 0.3 else 0
				solid[i] = 1 if wet and river[i] == 0 else 0
				if solid[i] == 0:
					land_cells += 1
		astar.region = Rect2i(0, 0, cols, rows)
		astar.cell_size = Vector2.ONE * CELL
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
		astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
		astar.update()
		for r in rows:
			for c in cols:
				var i := r * cols + c
				if solid[i] == 1:
					astar.set_point_solid(Vector2i(c, r), true)
					continue
				var s := 0.0
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = Vector2i(c, r) + o
					if n.x >= 0 and n.y >= 0 and n.x < cols and n.y < rows:
						s = maxf(s, absf(h[n.y * cols + n.x] - h[i]) / CELL)
				var cost := 1.0 + 60.0 * s * s + maxf(0.0, h[i] - b.sea_level) / 60.0
				if river[i] == 1:
					cost += 25.0
				astar.set_point_weight_scale(Vector2i(c, r), cost)
		label_land()

	func label_land() -> void:
		land.resize(cols * rows)
		land.fill(-1)
		for start in cols * rows:
			if solid[start] == 1 or land[start] >= 0:
				continue
			var id := land_size.size()
			var count := 0
			var stack := PackedInt32Array([start])
			land[start] = id
			while not stack.is_empty():
				var i := stack[stack.size() - 1]
				stack.remove_at(stack.size() - 1)
				count += 1
				var c := i % cols
				var r := i / cols
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nc: int = c + o.x
					var nr: int = r + o.y
					if nc < 0 or nr < 0 or nc >= cols or nr >= rows:
						continue
					var j := nr * cols + nc
					if solid[j] == 0 and land[j] < 0:
						land[j] = id
						stack.append(j)
			land_size.append(count)

	func centre(c: int, r: int) -> Vector2:
		return origin + Vector2((c + 0.5) * CELL, (r + 0.5) * CELL)

	func cell_of(p: Vector2) -> Vector2i:
		return Vector2i(clampi(int((p.x - origin.x) / CELL), 0, cols - 1),
				clampi(int((p.y - origin.y) / CELL), 0, rows - 1))

	func at(c: Vector2i) -> int:
		return c.y * cols + c.x

	func mark_road(p: Vector2, radius: float) -> void:
		var r := int(ceil(radius / CELL))
		var c0 := cell_of(p)
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := c0 + Vector2i(dx, dz)
				if c.x < 0 or c.y < 0 or c.x >= cols or c.y >= rows:
					continue
				if centre(c.x, c.y).distance_to(p) > radius + CELL * 0.5:
					continue
				road[at(c)] = 1
				if not astar.is_point_solid(c):
					astar.set_point_weight_scale(c, 0.35)

func _place_sites(b: HazoBiomes, g: _Grid) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = b.seed * 4241 + 77
	var cand: Array[Vector2i] = []
	for r in range(2, g.rows - 2):
		for c in range(2, g.cols - 2):
			var i := g.at(Vector2i(c, r))
			if g.solid[i] == 1 or g.h[i] < b.sea_level + 2.5:
				continue
			var lo := INF
			var hi := -INF
			for dr in range(-2, 3):
				for dc in range(-2, 3):
					var j := g.at(Vector2i(c + dc, r + dr))
					if g.solid[j] == 1:
						lo = -INF
						break
					lo = minf(lo, g.h[j])
					hi = maxf(hi, g.h[j])
				if lo == -INF:
					break
			if lo == -INF or hi - lo > 9.0:
				continue
			var p := g.centre(c, r)
			var base := b.base_height(p.x, p.y)
			if b._ice_weight_from(base, p.x, p.y) > 0.2:
				continue
			cand.append(Vector2i(c, r))
	for i in range(cand.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := cand[i]
		cand[i] = cand[j]
		cand[j] = tmp
	var area := float(g.land_cells) * CELL * CELL
	var majors := clampi(int(area / MAJOR_PER_AREA), MAJOR_MIN, MAJOR_MAX)
	_cand = cand
	_minis = majors * MINI_PER_LARGE
	var minors := int(round(majors * MINOR_PER_MAJOR))
	var quota := {}
	for id in g.land_size.size():
		var a := float(g.land_size[id]) * CELL * CELL
		var share := a / maxf(area, 1.0)
		var big := a >= MAJOR_LAND_MIN
		quota[id] = [maxi(1, int(round(majors * share))) if big else 0,
				int(round(minors * share + (0.5 if a > MAJOR_LAND_MIN * 0.3 else 0.0)))]
	for pass_major in [true, false]:
		var spacing: float = MAJOR_SPACING if pass_major else MINOR_SPACING
		var slot := 0 if pass_major else 1
		for cell in cand:
			var id := g.land[g.at(cell)]
			if id < 0 or quota[id][slot] <= 0:
				continue
			var p := g.centre(cell.x, cell.y)
			var ok := true
			for s in sites:
				var q: Vector3 = s["pos"]
				var need: float = spacing if (pass_major or not s["major"]) else maxf(spacing, MAJOR_SPACING * 0.5)
				if Vector2(q.x, q.z).distance_to(p) < need:
					ok = false
					break
			if not ok:
				continue
			var sum := 0.0
			var n := 0
			for dr in range(-1, 2):
				for dc in range(-1, 2):
					sum += g.h[g.at(cell + Vector2i(dc, dr))]
					n += 1
			var radius: float = MAJOR_RADIUS if pass_major else MINOR_RADIUS
			var pad_h := maxf(sum / n, b.sea_level + 2.0)
			_add_site(Vector3(p.x, pad_h, p.y), Tier.LARGE if pass_major else Tier.MEDIUM, id, rng)
			g.mark_road(p, radius)
			quota[id][slot] -= 1

func _add_site(pos: Vector3, tier: Tier, land: int, rng: RandomNumberGenerator) -> void:
	var t: Dictionary = TIERS[tier]
	var radius := float(t["radius"])
	sites.append({"pos": pos, "tier": tier, "major": tier == Tier.LARGE, "radius": radius,
			"land": land, "protect": radius + float(t["margin"]),
			"raiders": rng.randi_range(int(t["raiders"][0]), int(t["raiders"][1])),
			"kind_roll": rng.randi()})
	var bare := _bare_tiers.has(int(tier))
	if bare:
		_bare_pad[_ax.size()] = true
	_add_capsule(Vector2(pos.x, pos.z), Vector2(pos.x, pos.z), pos.y, pos.y, radius,
			float(t["shoulder"]), Paint.DIRT if bare else Paint.NONE)

var _cand: Array[Vector2i] = []
var _minis := 0

func _far_from_sites(p: Vector2, spacing: float) -> bool:
	for s in sites:
		var q: Vector3 = s["pos"]
		if Vector2(q.x, q.z).distance_to(p) < spacing + float(s["radius"]):
			return false
	return true

func _place_small(b: HazoBiomes) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = b.seed * 4241 + 91
	var radius := float(TIERS[Tier.SMALL]["radius"])
	for r in routes:
		var pts: PackedVector3Array = r["points"]
		var half := PAVED_HALF if int(r["paint"]) == Paint.PAVED else DIRT_HALF
		var walked := 0.0
		var next := SMALL_STEP * 0.5
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var c := pts[i]
			var seg := Vector2(c.x - a.x, c.z - a.z)
			var l := seg.length()
			while next <= walked + l and l > 0.01:
				var f := (next - walked) / l
				next += SMALL_STEP
				if rng.randf() >= SMALL_CHANCE:
					continue
				var along := seg / l
				var side := Vector2(-along.y, along.x) * (1.0 if rng.randf() < 0.5 else -1.0)
				var at := Vector2(lerpf(a.x, c.x, f), lerpf(a.z, c.z, f))
				var p := at + side * (half + radius + 3.0)
				var h := lerpf(a.y, c.y, f)
				if h < b.sea_level + 1.5 or absf(b.height(p.x, p.y) - h) > 6.0:
					continue
				if not _far_from_sites(p, SMALL_SPACING) or nearest_road(p.x, p.y).w < radius + 1.0:
					continue
				_add_site(Vector3(p.x, h, p.y), Tier.SMALL, -1, rng)
			walked += l

func _place_mini(b: HazoBiomes, g: _Grid) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = b.seed * 4241 + 103
	var left := _minis
	for cell in _cand:
		if left <= 0:
			break
		var p := g.centre(cell.x, cell.y) + Vector2(rng.randf_range(-8, 8), rng.randf_range(-8, 8))
		if not _far_from_sites(p, MINI_SPACING) or nearest_road(p.x, p.y).w < MINI_ROAD_GAP:
			continue
		var h := maxf(b.height(p.x, p.y), b.sea_level + 2.0)
		_add_site(Vector3(p.x, h, p.y), Tier.MINI, g.land[g.at(cell)], rng)
		left -= 1
	_cand = []

func protected_site(x: float, z: float) -> int:
	for i in sites.size():
		var q: Vector3 = sites[i]["pos"]
		var r := float(sites[i]["protect"])
		if absf(q.x - x) < r and absf(q.z - z) < r and Vector2(q.x, q.z).distance_to(Vector2(x, z)) < r:
			return i
	return -1

func pollution_at(x: float, z: float) -> float:
	var out := 0.0
	for s in sites:
		var k := float(TIERS[int(s["tier"])]["pollution"])
		if k <= 0.0:
			continue
		var q: Vector3 = s["pos"]
		if Vector2(q.x, q.z).distance_to(Vector2(x, z)) < float(s["radius"]):
			out = maxf(out, k)
	return out

func _connect(b: HazoBiomes, g: _Grid) -> void:
	var majors := []
	var minors := []
	for i in sites.size():
		(majors if sites[i]["major"] else minors).append(i)
	var pairs := []
	for i in majors.size():
		for j in range(i + 1, majors.size()):
			if sites[majors[i]]["land"] != sites[majors[j]]["land"]:
				continue
			var a: Vector3 = sites[majors[i]]["pos"]
			var c: Vector3 = sites[majors[j]]["pos"]
			pairs.append([a.distance_to(c), majors[i], majors[j]])
	pairs.sort_custom(func(p, q): return p[0] < q[0])
	var parent := {}
	for i in majors:
		parent[i] = i
	var find := func(x: int) -> int:
		while parent[x] != x:
			x = parent[x]
		return x
	var extra := []
	for p in pairs:
		var ra: int = find.call(p[1])
		var rb: int = find.call(p[2])
		if ra != rb:
			if _route(b, g, p[1], p[2], Paint.PAVED):
				parent[ra] = rb
		elif p[0] < MAJOR_SPACING * 2.2:
			extra.append(p)
	for k in mini(extra.size(), majors.size() / 3):
		_route(b, g, extra[k][1], extra[k][2], Paint.PAVED)
	var reached := []
	for i in minors:
		var p: Vector3 = sites[i]["pos"]
		var best := -1
		var best_d := INF
		for j in majors + reached:
			if sites[j]["land"] != sites[i]["land"]:
				continue
			var d := p.distance_to(sites[j]["pos"])
			if d < best_d:
				best_d = d
				best = j
		if best >= 0:
			_route(b, g, i, best, Paint.DIRT)
		reached.append(i)

func _route(b: HazoBiomes, g: _Grid, from: int, to: int, paint: Paint) -> bool:
	var a: Vector3 = sites[from]["pos"]
	var c: Vector3 = sites[to]["pos"]
	var path := g.astar.get_id_path(g.cell_of(Vector2(a.x, a.z)), g.cell_of(Vector2(c.x, c.z)))
	if path.size() < 2:
		return false
	var run: Array[Vector2i] = []
	var made := false
	for i in path.size():
		var on_road := g.road[g.at(path[i])] == 1
		if not on_road:
			if run.is_empty() and i > 0:
				run.append(path[i - 1])
			run.append(path[i])
		elif not run.is_empty():
			run.append(path[i])
			made = _shape(b, g, run, paint) or made
			run = []
	if run.size() >= 2:
		made = _shape(b, g, run, paint) or made
	return made

func _shape(b: HazoBiomes, g: _Grid, cells: Array[Vector2i], paint: Paint) -> bool:
	if cells.size() < 2:
		return false
	var pts := PackedVector2Array()
	for cell in cells:
		pts.append(g.centre(cell.x, cell.y))
	var pins := [NAN, NAN]
	var holds := [0.0, 0.0]
	for e in 2:
		var k := 0 if e == 0 else pts.size() - 1
		var site := _site_at(pts[k])
		if site >= 0:
			var s: Vector3 = sites[site]["pos"]
			pts[k] = Vector2(s.x, s.z)
			pins[e] = s.y
			holds[e] = float(sites[site]["radius"])
		else:
			var n := nearest_road(pts[k].x, pts[k].y)
			if n.w < CELL * 1.5:
				pts[k] = Vector2(n.x, n.z)
				pins[e] = n.y
				holds[e] = PAVED_HALF + 2.0
	pts = _rdp(pts, CELL * 0.6)
	for k in 2:
		pts = _chaikin(pts)
	pts = _resample(pts, RESAMPLE)
	if pts.size() < 2:
		return false
	var hs := PackedFloat32Array()
	for p in pts:
		hs.append(b.height(p.x, p.y))
	_smooth_heights(hs, pins, holds, b.sea_level)
	var half := PAVED_HALF if paint == Paint.PAVED else DIRT_HALF
	var shoulder := PAVED_SHOULDER if paint == Paint.PAVED else DIRT_SHOULDER
	var line := PackedVector3Array()
	for k in pts.size():
		line.append(Vector3(pts[k].x, hs[k], pts[k].y))
		if k > 0:
			_add_capsule(pts[k - 1], pts[k], hs[k - 1], hs[k], half, shoulder, paint)
		g.mark_road(pts[k], half + CELL * 0.25)
	routes.append({"points": line, "paint": paint})
	return true

func _site_at(p: Vector2) -> int:
	for i in sites.size():
		var s: Vector3 = sites[i]["pos"]
		if Vector2(s.x, s.z).distance_to(p) <= float(sites[i]["radius"]) + CELL:
			return i
	return -1

static func _smooth_heights(hs: PackedFloat32Array, pins: Array, holds: Array, sea: float) -> void:
	var n := hs.size()
	for pass_ in 6:
		var prev := hs.duplicate()
		for i in range(1, n - 1):
			var s := 0.0
			var c := 0
			for k in range(maxi(0, i - 4), mini(n, i + 5)):
				s += prev[k]
				c += 1
			hs[i] = s / c
	var step := RESAMPLE * MAX_GRADE
	for i in range(1, n):
		hs[i] = clampf(hs[i], hs[i - 1] - step, hs[i - 1] + step)
	for i in range(n - 2, -1, -1):
		hs[i] = clampf(hs[i], hs[i + 1] - step, hs[i + 1] + step)
	var ramp := maxi(1, int(60.0 / RESAMPLE))
	for e in 2:
		var pin: float = pins[e]
		if is_nan(pin):
			continue
		var hold := mini(n - 1, int(ceil(float(holds[e]) / RESAMPLE)))
		var kh := hold if e == 0 else n - 1 - hold
		var delta := pin - hs[kh]
		for j in mini(n, hold + ramp + 1):
			var k := j if e == 0 else n - 1 - j
			if j <= hold:
				hs[k] = pin
			else:
				hs[k] += delta * (1.0 - float(j - hold) / ramp)
	for i in n:
		hs[i] = maxf(hs[i], sea + 0.8)

func _add_capsule(a: Vector2, c: Vector2, ha: float, hc: float, half: float,
		shoulder: float, paint: Paint) -> void:
	_ax.append(a.x)
	_az.append(a.y)
	_bx.append(c.x)
	_bz.append(c.y)
	_ha.append(ha)
	_hb.append(hc)
	_half.append(half)
	_shoulder.append(shoulder)
	_paint.append(paint)

func _index() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in _ax.size():
		var reach := _half[i] + _shoulder[i]
		lo = lo.min(Vector2(minf(_ax[i], _bx[i]), minf(_az[i], _bz[i])) - Vector2.ONE * reach)
		hi = hi.max(Vector2(maxf(_ax[i], _bx[i]), maxf(_az[i], _bz[i])) + Vector2.ONE * reach)
	if _ax.is_empty():
		return
	_origin = lo
	_cols = int(ceil((hi.x - lo.x) / INDEX_CELL)) + 1
	_rows = int(ceil((hi.y - lo.y) / INDEX_CELL)) + 1
	_cells.clear()
	_cells.resize(_cols * _rows)
	for i in _ax.size():
		var reach := _half[i] + _shoulder[i] + 1.0
		var c0 := int((minf(_ax[i], _bx[i]) - reach - lo.x) / INDEX_CELL)
		var c1 := int((maxf(_ax[i], _bx[i]) + reach - lo.x) / INDEX_CELL)
		var r0 := int((minf(_az[i], _bz[i]) - reach - lo.y) / INDEX_CELL)
		var r1 := int((maxf(_az[i], _bz[i]) + reach - lo.y) / INDEX_CELL)
		for r in range(maxi(r0, 0), mini(r1, _rows - 1) + 1):
			for c in range(maxi(c0, 0), mini(c1, _cols - 1) + 1):
				var ids := _cells[r * _cols + c]
				ids.append(i)
				_cells[r * _cols + c] = ids

static func _rdp(pts: PackedVector2Array, eps: float) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var keep := PackedByteArray()
	keep.resize(pts.size())
	keep[0] = 1
	keep[pts.size() - 1] = 1
	var stack := [[0, pts.size() - 1]]
	while not stack.is_empty():
		var span: Array = stack.pop_back()
		var a: int = span[0]
		var c: int = span[1]
		var best := -1
		var best_d := eps
		for i in range(a + 1, c):
			var q := Geometry2D.get_closest_point_to_segment(pts[i], pts[a], pts[c])
			var d := q.distance_to(pts[i])
			if d > best_d:
				best_d = d
				best = i
		if best >= 0:
			keep[best] = 1
			stack.append([a, best])
			stack.append([best, c])
	var out := PackedVector2Array()
	for i in pts.size():
		if keep[i] == 1:
			out.append(pts[i])
	return out

static func _chaikin(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array([pts[0]])
	for i in pts.size() - 1:
		out.append(pts[i].lerp(pts[i + 1], 0.25))
		out.append(pts[i].lerp(pts[i + 1], 0.75))
	out.append(pts[pts.size() - 1])
	return out

static func _resample(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	var carry := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var c := pts[i + 1]
		var seg := a.distance_to(c)
		var d := step - carry
		while d <= seg:
			out.append(a.lerp(c, d / seg))
			d += step
		carry = seg - (d - step)
	if out[out.size() - 1].distance_to(pts[pts.size() - 1]) > 0.5:
		out.append(pts[pts.size() - 1])
	return out
