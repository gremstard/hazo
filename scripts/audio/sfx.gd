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
