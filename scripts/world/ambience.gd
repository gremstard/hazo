class_name HazoAmbience
extends Node3D

const WIND := Vector3(3.2, 0.0, 1.1)
const SAMPLE_EVERY := 0.4
const FADE_PER_SEC := 0.35

var biomes: HazoBiomes

var _snow: GPUParticles3D
var _sand: GPUParticles3D
var _snow_target := 0.0
var _sand_target := 0.0
var _t := 0.0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_snow = _make_snow()
	_sand = _make_sand()
	add_child(_snow)
	add_child(_sand)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or biomes == null:
		return
	var at := cam.global_position
	_t += delta
	if _t >= SAMPLE_EVERY:
		_t = 0.0
		_sample(at)
	_snow.global_position = at + Vector3(-WIND.x * 2.0, 14.0, -WIND.z * 2.0)
	var ground: float = biomes.height(at.x, at.z)
	_sand.global_position = Vector3(at.x - WIND.x * 3.0, ground + 0.6, at.z - WIND.z * 3.0)
	_fade(_snow, _snow_target, delta)
	_fade(_sand, _sand_target, delta)

func _sample(at: Vector3) -> void:
	var temp: float = biomes.temperature(at.x, at.z)
	_snow_target = biomes.snow_cover_for(temp)
	var hz: Vector2 = biomes.height_and_zone(at.x, at.z)
	var on_dunes: bool = int(hz.y) == HazoBiomes.Zone.DESERT_DUNES
	var above_ground: float = at.y - hz.x
	_sand_target = 1.0 if on_dunes and above_ground < 6.0 else 0.0

func _fade(p: GPUParticles3D, target: float, delta: float) -> void:
	p.amount_ratio = move_toward(p.amount_ratio, target, FADE_PER_SEC * delta)
	p.emitting = p.amount_ratio > 0.01

func _make_snow() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Snowfall"
	p.amount = 2200
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.amount_ratio = 0.0
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 60, 80))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(34, 2, 34)
	m.direction = Vector3(WIND.x, -3.0, WIND.z).normalized()
	m.spread = 12.0
	m.initial_velocity_min = 1.6
	m.initial_velocity_max = 2.6
	m.gravity = Vector3(0, -0.6, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 4.0
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.15
	m.scale_min = 0.7
	m.scale_max = 1.3
	p.process_material = m
	p.draw_pass_1 = _flake_mesh(0.10, Color(1, 1, 1, 0.95))
	return p

func _make_sand() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "BlowingSand"
	p.amount = 1400
	p.lifetime = 2.6
	p.preprocess = 2.6
	p.amount_ratio = 0.0
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 20, 80))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(16, 0.5, 16)
	m.direction = WIND.normalized()
	m.spread = 8.0
	m.initial_velocity_min = 6.0
	m.initial_velocity_max = 10.0
	m.gravity = Vector3(0, -0.4, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.2
	m.turbulence_noise_scale = 2.5
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.2
	m.scale_min = 0.6
	m.scale_max = 1.6
	p.process_material = m
	p.draw_pass_1 = _flake_mesh(0.06, Color(0.92, 0.80, 0.56, 0.8))
	return p

func _flake_mesh(size: float, color: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.disable_receive_shadows = true
	q.material = mat
	return q
