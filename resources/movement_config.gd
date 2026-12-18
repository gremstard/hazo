class_name MovementConfig
extends Resource

@export_group("Speeds (m/s)")
@export var crouch_speed: float = 1.4
@export var walk_speed: float = 2.25
@export var jog_speed: float = 4.0
@export var run_speed: float = 7.0
@export var sprint_speed: float = 10.0

@export_group("Acceleration")
@export var ground_accel: float = 12.0
@export var ground_decel: float = 16.0
@export_range(0.0, 1.0) var air_control: float = 0.25

@export_group("Jump heights (m)")
@export var jump_height_standing: float = 1.5
@export var jump_height_normal: float = 1.1
@export var jump_height_jog: float = 0.75
@export var jump_height_run: float = 0.5
@export var jump_height_sprint: float = 0.2

@export_group("Air")
@export var gravity: float = 24.0
@export var fall_gravity_multiplier: float = 1.35
@export var coyote_time: float = 0.12
@export var jump_buffer: float = 0.15
@export var terminal_velocity: float = 55.0

@export_group("Crouch")
@export var stand_height: float = 1.85
@export var crouch_height: float = 1.0
@export var eye_height_stand: float = 1.60
@export var eye_height_crouch: float = 0.85
@export var crawl_height: float = 0.72
@export var eye_height_crawl: float = 0.38
@export var crawl_speed: float = 0.9
@export var crouch_transition_speed: float = 10.0

@export_group("Slide")
@export var slide_min_speed: float = 6.0
@export var slide_entry_speed: float = 11.0
@export var slide_friction: float = 7.0
@export var slide_exit_speed: float = 3.0
@export var slide_max_time: float = 1.4
@export var slide_cooldown: float = 0.5
@export var slide_steer_rate: float = 1.2
@export var slide_height: float = 0.8
@export var slide_slope_min: float = 0.1
@export var slide_min_speed_downhill: float = 3.5
@export var slide_slope_pull: float = 0.8
@export var slide_max_speed: float = 14.0

@export_group("Roll / dodge")
@export var roll_speed: float = 7.5
@export var roll_time: float = 0.6
@export var roll_cooldown: float = 0.65
@export var roll_height: float = 0.9

@export_group("Mantle / vault")
@export var mantle_max_height: float = 1.4
@export var mantle_min_height: float = 0.35
@export var step_max_height: float = 0.65
@export var mantle_reach: float = 0.65
@export var mantle_clearance: float = 1.0
@export var mantle_time: float = 0.55
@export var mantle_cooldown: float = 0.3
@export var mantle_min_approach_speed: float = 0.5

@export_group("Camera / True FPS")
@export var mouse_sensitivity: float = 0.25
@export var pitch_limit_degrees: float = 89.0
@export_range(0.0, 1.0) var movement_tfps: float = 1.0
@export_range(0.0, 1.0) var rotation_tfps: float = 1.0
@export var eye_offset: Vector3 = Vector3(0.0, 0.20, -0.30)
