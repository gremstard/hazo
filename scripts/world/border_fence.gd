class_name HazoBorderFence
extends Node3D

const GATE_MODEL := "res://assets/packs/all_fences/gate.glb"
const GATE_SCALE := 2.0
const SINK := 0.3
const WALL_HEIGHT := 40.0
const WALL_THICKNESS := 0.6
const STRANDS := [0.18, 0.42]
const BARB_SPACING := 0.7
const POST_RADIUS := 0.05
const CHUNK_PANELS := 48
const VISIBLE_RANGE := 500.0
const NO_MANTLE_GROUP := &"no_mantle"

var biomes: HazoBiomes
var runs: Array = []

var _gate: Mesh
var _gate_box: AABB
var _module := 2.0
var _panel_height := 2.5

func build(b: HazoBiomes) -> void:
	biomes = b
	for c in get_children():
		c.queue_free()
	runs.clear()
	_load_gate()
	var half := b.map_size * 0.5
	var inset := 0.8
	_side(Vector2(-half.x, -half.y + inset), Vector2(half.x, -half.y + inset))
	_side(Vector2(-half.x, half.y - inset), Vector2(half.x, half.y - inset))
	_side(Vector2(-half.x + inset, -half.y), Vector2(-half.x + inset, half.y))
	_side(Vector2(half.x - inset, -half.y), Vector2(half.x - inset, half.y))
	_build_meshes()

func _load_gate() -> void:
	if _gate != null:
		return
	var ps := load(GATE_MODEL) as PackedScene
	var root := ps.instantiate()
	var mi := root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_gate = HazoPackImport.prepare(mi.mesh.duplicate(true))
	_gate_box = _gate.get_aabb()
	root.free()
	_module = _gate_box.size.x * GATE_SCALE
	_panel_height = _gate_box.size.y * GATE_SCALE

const WADE_DEPTH := 2.5

func _side(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	var steps := int(ceil(length / _module))
	var run := PackedVector3Array()
	var has_land := false
	for i in steps + 1:
		var p := a.lerp(b, float(i) / float(steps))
		var g: float = biomes.height(p.x, p.y)
		if g > biomes.sea_level - WADE_DEPTH:
			run.append(Vector3(p.x, g, p.y))
			has_land = has_land or g > biomes.sea_level + 0.3
		else:
			_close_run(run, has_land)
			run = PackedVector3Array()
			has_land = false
	_close_run(run, has_land)

func _close_run(run: PackedVector3Array, has_land: bool) -> void:
	if has_land and run.size() >= 2:
		runs.append(run)

func _panel_transform(q: Vector3, p: Vector3) -> Transform3D:
	var along := p - q
	var flat := Vector3(along.x, 0.0, along.z).normalized()
	var side := flat.cross(Vector3.UP)
	var basis := Basis(along / _gate_box.size.x,
			Vector3.UP * GATE_SCALE,
			side * GATE_SCALE)
	var origin := q - basis * Vector3(_gate_box.position.x, _gate_box.position.y, 0.0) \
			- Vector3(0.0, SINK, 0.0)
	return Transform3D(basis, origin)

func _build_meshes() -> void:
	var panel_count := 0
	for r in runs:
		panel_count += r.size() - 1
	if panel_count == 0:
		return

	var pipe_tex: Texture2D = null
	for s in _gate.get_surface_count():
		var m := _gate.surface_get_material(s) as ShaderMaterial
		if m != null and m.shader.resource_path != HazoPackImport.TOON_CUTOUT:
			pipe_tex = m.get_shader_parameter("albedo_texture")
	var rust := HazoPackImport.toon_material(Color(1, 1, 1), pipe_tex)
	var wire := HazoPackImport.toon_material(Color(0.26, 0.25, 0.24))

	var post_len: float = _panel_height + SINK + STRANDS[STRANDS.size() - 1] + 0.12
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = POST_RADIUS
	post_mesh.bottom_radius = POST_RADIUS
	post_mesh.height = post_len
	post_mesh.radial_segments = 8
	post_mesh.rings = 1
	post_mesh.material = rust
	var strand_mesh := BoxMesh.new()
	strand_mesh.size = Vector3(1.0, 0.025, 0.025)
	strand_mesh.material = wire
	var barb_mesh := BoxMesh.new()
	barb_mesh.size = Vector3(0.16, 0.02, 0.02)
	barb_mesh.material = wire

	var body := StaticBody3D.new()
	body.name = "Wall"
	body.add_to_group(NO_MANTLE_GROUP)
	add_child(body)

	var top := _panel_height - SINK
	var chunk := _new_chunk()
	for r in runs:
		for i in r.size():
			var p: Vector3 = r[i]
			chunk.posts.append(Transform3D(Basis(),
					p + Vector3(0, post_len * 0.5 - SINK - 0.1, 0)))
			if i == 0:
				continue
			var q: Vector3 = r[i - 1]
			chunk.panels.append(_panel_transform(q, p))
			for h in STRANDS:
				var a := q + Vector3(0, top + h, 0)
				var b := p + Vector3(0, top + h, 0)
				chunk.strands.append(_stretch(a, b))
				var n := int(a.distance_to(b) / BARB_SPACING)
				for k in n:
					var at := a.lerp(b, (float(k) + 0.5) / float(n))
					chunk.barbs.append(Transform3D(
							Basis(Vector3.UP, PI * 0.25 * (k % 2 * 2 - 1)), at))
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			var span := Vector2(p.x - q.x, p.z - q.z).length()
			box.size = Vector3(span + 0.2, WALL_HEIGHT, WALL_THICKNESS)
			shape.shape = box
			var mid := (p + q) * 0.5
			var ground: float = minf(p.y, q.y)
			var yaw := atan2(-(p.z - q.z), p.x - q.x)
			shape.transform = Transform3D(Basis(Vector3.UP, yaw),
					Vector3(mid.x, ground - 2.0 + WALL_HEIGHT * 0.5, mid.z))
			body.add_child(shape)
			if chunk.panels.size() >= CHUNK_PANELS:
				_emit_chunk(chunk, post_mesh, strand_mesh, barb_mesh)
				chunk = _new_chunk()
		_emit_chunk(chunk, post_mesh, strand_mesh, barb_mesh)
		chunk = _new_chunk()

func _new_chunk() -> Dictionary:
	return {"panels": [], "posts": [], "strands": [], "barbs": []}

func _emit_chunk(chunk: Dictionary, post_mesh: Mesh, strand_mesh: Mesh,
		barb_mesh: Mesh) -> void:
	if chunk.panels.is_empty():
		return
	for pair in [[_gate, chunk.panels], [post_mesh, chunk.posts],
			[strand_mesh, chunk.strands], [barb_mesh, chunk.barbs]]:
		var xfs: Array = pair[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[0]
		mm.instance_count = xfs.size()
		for k in xfs.size():
			mm.set_instance_transform(k, xfs[k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = VISIBLE_RANGE
		add_child(mi)

func _stretch(a: Vector3, b: Vector3) -> Transform3D:
	var d := b - a
	var len := d.length()
	if len < 0.001:
		return Transform3D(Basis(), a)
	var x := d / len
	var up := Vector3.UP
	var z := x.cross(up).normalized()
	var y := z.cross(x).normalized()
	var basis := Basis(x * len, y, z)
	return Transform3D(basis, (a + b) * 0.5)

func fenced_length() -> float:
	var total := 0.0
	for r in runs:
		for i in range(1, r.size()):
			total += (r[i] as Vector3).distance_to(r[i - 1])
	return total
