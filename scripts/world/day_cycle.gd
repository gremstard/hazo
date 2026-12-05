@tool
class_name DayCycle
extends Node

@export var sun: DirectionalLight3D

@export_group("Time")
@export var day_length_seconds: float = 300.0
@export_range(0.0, 1.0) var time_of_day: float = 0.32:
	set(v):
		time_of_day = fposmod(v, 1.0)
		_apply()
@export var paused: bool = false
@export var animate_in_editor: bool = false

@export_group("Sun")
@export var azimuth_degrees: float = -35.0
@export var day_energy: float = 1.15
@export var night_energy: float = 0.06
@export var day_color: Color = Color(1.0, 0.96, 0.88)
@export var sunset_color: Color = Color(1.0, 0.62, 0.34)
@export var night_color: Color = Color(0.55, 0.66, 0.95)
@export var twilight_band: float = 0.25

signal time_changed(time_of_day: float)

func _ready() -> void:
	_apply()

func _process(delta: float) -> void:
	if paused or day_length_seconds <= 0.0:
		return
	if Engine.is_editor_hint() and not animate_in_editor:
		return
	time_of_day = fposmod(time_of_day + delta / day_length_seconds, 1.0)
	time_changed.emit(time_of_day)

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
