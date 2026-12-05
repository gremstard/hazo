@tool
class_name DayCycle
extends Node

@export var sun: DirectionalLight3D

@export_group("Time")
@export var cycle_seconds: float = 3600.0
@export_range(0.1, 0.9) var day_fraction: float = 2.0 / 3.0
@export var shared_clock: bool = false
@export_range(0.0, 1.0) var time_of_day: float = 0.32:
	set(v):
		time_of_day = fposmod(v, 1.0)
		phase = _tod_to_phase(time_of_day)
		_apply()
var phase: float = 0.1
@export var paused: bool = false
@export var animate_in_editor: bool = false

@export_group("Sun")
@export var azimuth_degrees: float = -35.0
@export var day_energy: float = 1.15
@export var night_energy: float = 0.06
@export var day_color: Color = Color(1.0, 0.96, 0.88)
@export var sunset_color: Color = Color(1.0, 0.62, 0.34)
@export var night_color: Color = Color(0.55, 0.66, 0.95)
const SHARED_EPOCH := 1767225600
@export var twilight_band: float = 0.25

signal time_changed(time_of_day: float)

func _ready() -> void:
	_apply()

func _process(delta: float) -> void:
	if paused or cycle_seconds <= 0.0:
		return
	if Engine.is_editor_hint() and not animate_in_editor:
		return
	if shared_clock:
		phase = shared_phase(Time.get_unix_time_from_system(), cycle_seconds)
	else:
		phase = fposmod(phase + delta / cycle_seconds, 1.0)
	time_of_day = _phase_to_tod(phase)
	time_changed.emit(time_of_day)

static func shared_phase(unix: float, cycle: float = 3600.0) -> float:
	return fposmod((unix - SHARED_EPOCH) / cycle, 1.0)

func _phase_to_tod(p: float) -> float:
	p = fposmod(p, 1.0)
	if p < day_fraction:
		return fposmod(0.25 + 0.5 * p / day_fraction, 1.0)
	return fposmod(0.75 + 0.5 * (p - day_fraction) / (1.0 - day_fraction), 1.0)

func _tod_to_phase(t: float) -> float:
	var since_sunrise: float = fposmod(t - 0.25, 1.0)
	if since_sunrise < 0.5:
		return since_sunrise / 0.5 * day_fraction
	return day_fraction + (since_sunrise - 0.5) / 0.5 * (1.0 - day_fraction)

func _apply() -> void:
	if sun == null:
		return
	sun.rotation_degrees = Vector3(time_of_day * 360.0 + 90.0, azimuth_degrees, 0.0)

	var elevation: float = sun.global_transform.basis.z.y
	var daylight: float = clampf(
			inverse_lerp(-twilight_band * 0.4, twilight_band, elevation), 0.0, 1.0)
	var warmth: float = clampf(1.0 - absf(elevation) / twilight_band, 0.0, 1.0)

	sun.light_energy = lerpf(night_energy, day_energy, daylight)
	sun.light_color = night_color.lerp(day_color, daylight).lerp(sunset_color, warmth * daylight)
	sun.shadow_enabled = true

func set_time(t: float) -> void:
	time_of_day = t
