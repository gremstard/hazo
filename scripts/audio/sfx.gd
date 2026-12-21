class_name HazoSfx
extends RefCounted

const RATE := 22050

static var _cache := {}

static func play_at(parent: Node, kind: String, at: Vector3, volume_db := 0.0) -> void:
	if parent == null or not parent.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var s := stream(kind)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db
	p.unit_size = 6.0
	p.max_distance = 45.0
	p.pitch_scale = randf_range(0.94, 1.06)
	parent.add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)

static func play_file(parent: Node, path: String, at: Vector3, volume_db := 0.0, far := 45.0) -> void:
	if parent == null or not parent.is_inside_tree() or DisplayServer.get_name() == "headless" \
			or not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.volume_db = volume_db
	p.unit_size = 8.0
	p.max_distance = far
	p.pitch_scale = randf_range(0.96, 1.04)
	parent.add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)

static func gun(parent: Node, kind: String, at: Vector3) -> void:
	var shot := HazoGuns.is_gun(StringName(kind))
	play_file(parent, "res://assets/sfx/guns/%s.ogg" % kind, at, 0.0 if shot else -4.0,
			160.0 if shot else 25.0)

static func surface(fx_kind: String) -> String:
	var base := fx_kind.trim_suffix("_dull")
	if base == "wood":
		return "chop"
	if base in ["stone", "quartz", "pyrite", "soil_stone", "soil_gravel"]:
		return "chip"
	if base == "steel":
		return "metal"
	if base == "stamp":
		return "bash"
	if base.begins_with("soil_"):
		return "thud"
	return ""

static func weapon(cls: String, act: String) -> String:
	if act in ["jab", "throw", "draw"]:
		return "stab"
	match cls:
		"heavy": return "bash"
		"technical": return "cut"
		"ranged": return "stab"
	return "flesh"

static func stream(kind: String) -> AudioStreamWAV:
	if _cache.has(kind):
		return _cache[kind]
	var s: AudioStreamWAV
	match kind:
		"clang": s = _make([[1180.0, 0.5, 6.0], [2730.0, 0.32, 8.0], [4110.0, 0.22, 11.0],
				[5370.0, 0.12, 14.0]], 0.35, 60.0, 0.6)
		"block": s = _make([[210.0, 0.55, 18.0], [870.0, 0.22, 22.0], [1640.0, 0.1, 30.0]],
				0.45, 45.0, 0.28)
		"flesh": s = _make([[95.0, 0.7, 20.0], [160.0, 0.3, 28.0]], 0.5, 35.0, 0.22)
		"break": s = _make([[140.0, 0.6, 9.0], [610.0, 0.25, 16.0], [1320.0, 0.15, 20.0]],
				0.7, 14.0, 0.45)
		"cut": s = _make([[320.0, 0.2, 40.0], [1250.0, 0.08, 50.0]], 0.8, 24.0, 0.2)
		"bash": s = _make([[58.0, 0.85, 12.0], [104.0, 0.45, 16.0], [300.0, 0.12, 30.0]],
				0.45, 22.0, 0.32)
		"stab": s = _make([[240.0, 0.45, 32.0], [520.0, 0.15, 45.0]], 0.55, 45.0, 0.14)
		"chop": s = _make([[180.0, 0.6, 26.0], [420.0, 0.3, 34.0], [950.0, 0.12, 44.0]],
				0.35, 50.0, 0.2)
		"chip": s = _make([[1900.0, 0.3, 40.0], [3100.0, 0.2, 52.0]], 0.6, 70.0, 0.15)
		"thud": s = _make([[70.0, 0.6, 24.0], [130.0, 0.25, 30.0]], 0.5, 30.0, 0.2)
		"snap": s = _make([[2300.0, 0.35, 9.0], [3870.0, 0.2, 13.0], [160.0, 0.5, 40.0]],
				0.9, 55.0, 0.5)
		"metal": s = _make([[620.0, 0.4, 14.0], [1480.0, 0.25, 18.0], [2650.0, 0.12, 24.0]],
				0.3, 50.0, 0.35)
		_: return null
	_cache[kind] = s
	return s

static func _make(partials: Array, noise: float, noise_decay: float, length: float) -> AudioStreamWAV:
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(partials))
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for pt in partials:
			v += sin(TAU * float(pt[0]) * t) * float(pt[1]) * exp(-float(pt[2]) * t)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
		v += lp * noise * exp(-noise_decay * t)
		v *= minf(1.0, t / 0.002)
		data.encode_s16(i * 2, int(clampf(v * 0.6, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s
