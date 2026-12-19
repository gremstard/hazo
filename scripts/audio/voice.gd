extends Node

const BUS := &"Voice"
const MIC_BUS := &"VoiceMic"
const RATE := 16000
const PACKET := 960
const GATE := 0.02
const HANG := 0.4

var talking := false
var active := false

var _mic: AudioStreamPlayer
var _capture: AudioEffectCapture
var _pending := PackedFloat32Array()
var _phase := 0.0
var _hang := 0.0
var _voices := {}
static var _decode := PackedFloat32Array()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_table()
	if DisplayServer.get_name() == "headless":
		return
	ensure_buses()
	GameSettings._apply_one(&"audio", &"voice_volume", GameSettings.get_value(&"audio", &"voice_volume"))
	Net.voice_heard.connect(_on_heard)

static func ensure_buses() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, &"Master")
	if AudioServer.get_bus_index(MIC_BUS) < 0:
		AudioServer.add_bus()
		var m := AudioServer.bus_count - 1
		AudioServer.set_bus_name(m, MIC_BUS)
		AudioServer.set_bus_mute(m, true)
		AudioServer.add_bus_effect(m, AudioEffectCapture.new())

func _mode() -> int:
	return int(GameSettings.get_value(&"audio", &"voice_chat"))

func _process(delta: float) -> void:
	var want_mic := active and _mode() != 2 and DisplayServer.get_name() != "headless"
	if want_mic and _mic == null:
		_start_mic()
	elif not want_mic and _mic != null:
		_stop_mic()
	if _mic == null or _capture == null:
		talking = false
		return
	var n := _capture.get_frames_available()
	if n <= 0:
		return
	var frames := _capture.get_buffer(n)
	var loud := 0.0
	for f in frames:
		loud += (f.x + f.y) * (f.x + f.y) * 0.25
	loud = sqrt(loud / frames.size())
	if _mode() == 0:
		talking = Input.is_action_pressed(&"voice") and not Chat.typing
	else:
		_hang = HANG if loud > GATE else _hang - delta
		talking = _hang > 0.0
	if not talking:
		_pending.clear()
		return
	var step := AudioServer.get_mix_rate() / float(RATE)
	while _phase < frames.size():
		var f: Vector2 = frames[int(_phase)]
		_pending.append((f.x + f.y) * 0.5)
		_phase += step
	_phase -= frames.size()
	while _pending.size() >= PACKET:
		Net.send_voice(encode(_pending.slice(0, PACKET)))
		_pending = _pending.slice(PACKET)

func _start_mic() -> void:
	ensure_buses()
	_capture = AudioServer.get_bus_effect(AudioServer.get_bus_index(MIC_BUS), 0) as AudioEffectCapture
	_mic = AudioStreamPlayer.new()
	_mic.stream = AudioStreamMicrophone.new()
	_mic.bus = MIC_BUS
	add_child(_mic)
	_mic.play()

func _stop_mic() -> void:
	_mic.queue_free()
	_mic = null
	talking = false
	if _capture != null:
		_capture.clear_buffer()

func _on_heard(peer: int, data: PackedByteArray) -> void:
	var p := Session.get_player(peer) if Session.players != null else null
	if p == null:
		return
	var v: AudioStreamPlayer3D = _voices.get(peer)
	if v == null or not is_instance_valid(v):
		v = AudioStreamPlayer3D.new()
		v.name = "Voice"
		var g := AudioStreamGenerator.new()
		g.mix_rate = RATE
		g.buffer_length = 0.5
		v.stream = g
		v.bus = BUS
		v.unit_size = 4.0
		v.max_distance = Net.VOICE_HEARD
		v.position = Vector3(0, 1.6, 0)
		p.add_child(v)
		_voices[peer] = v
	if not v.playing:
		v.play()
	var pb := v.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var samples := decode(data)
	if pb.get_frames_available() < samples.size():
		return
	var out := PackedVector2Array()
	out.resize(samples.size())
	for i in samples.size():
		out[i] = Vector2(samples[i], samples[i])
	pb.push_buffer(out)

static func _build_table() -> void:
	if not _decode.is_empty():
		return
	_decode.resize(256)
	for u in 256:
		var x := ~u & 0xFF
		var neg := x & 0x80
		var e := (x >> 4) & 0x07
		var mant := x & 0x0F
		var s := (((mant << 3) + 0x84) << e) - 0x84
		_decode[u] = float(-s if neg != 0 else s) / 32768.0

static func encode(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(samples.size())
	for i in samples.size():
		var s := clampi(int(samples[i] * 32767.0), -32767, 32767)
		var neg := 0
		if s < 0:
			neg = 0x80
			s = -s
		s = mini(s + 0x84, 32767)
		var e := 7
		var mask := 0x4000
		while e > 0 and (s & mask) == 0:
			e -= 1
			mask >>= 1
		var mant := (s >> (e + 3)) & 0x0F
		out[i] = ~(neg | (e << 4) | mant) & 0xFF
	return out

static func decode(data: PackedByteArray) -> PackedFloat32Array:
	_build_table()
	var out := PackedFloat32Array()
	out.resize(data.size())
	for i in data.size():
		out[i] = _decode[data[i]]
	return out
