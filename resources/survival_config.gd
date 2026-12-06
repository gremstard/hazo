class_name SurvivalConfig
extends Resource

@export_group("Health")
@export var max_health: float = 100.0
@export var regen_per_second: float = 0.08
@export var regen_water_low: float = 40.0
@export var regen_water_full: float = 90.0
@export var heal_delay: float = 45.0
@export var starving_damage: float = 0.04
@export var thirst_damage: float = 0.40

@export_group("Food and water")
@export var food_per_second: float = 100.0 / 5400.0
@export var water_per_second: float = 100.0 / 3600.0
@export var drain_jog: float = 1.4
@export var drain_run: float = 1.9
@export var drain_sprint: float = 2.5
@export var respawn_food: float = 60.0
@export var respawn_water: float = 60.0

@export_group("Stamina")
@export var max_stamina: float = 100.0
@export var cost_jog: float = 2.5
@export var cost_run: float = 6.0
@export var cost_sprint: float = 10.0
@export var cost_jump: float = 8.0
@export var cost_roll: float = 14.0
@export var cost_slide: float = 6.0
@export var cost_mantle: float = 5.0
@export var cost_hit: float = 4.0
@export var cost_swing: float = 6.0
@export var cost_jab: float = 4.0
@export var cost_swipe: float = 3.0
@export var cost_throw: float = 6.0
@export var cost_spark: float = 1.0
@export var cost_overhead: float = 7.0
@export var regen_stamina: float = 14.0
@export var regen_delay: float = 0.9
@export var tired_regen_factor: float = 0.2
@export var stamina_food_full: float = 70.0
@export var exhausted_until: float = 20.0

@export_group("Guard")
@export var parry_window: float = 0.25
@export var guard_arc: float = 75.0
@export var block_stamina: float = 0.5
@export var guard_relock: float = 0.35
@export var guard_break_lock: float = 1.2
@export var parry_stagger: float = 0.9

@export_group("Blows")
@export var head_from_eye: float = 0.22
@export var head_multiplier: float = 1.5
@export var jab_speed_bonus: float = 0.065
@export var fall_blow_bonus: float = 0.1
@export var fall_blow_cap: float = 2.0
@export var charge_speed: float = 5.5
@export var charge_knock: float = 1.6
@export var charge_stagger: float = 1.0
@export var triangle_win: float = 1.25
@export var triangle_lose: float = 0.8
@export var technical_parry_stagger: float = 2.0
@export var passive_block_stamina: float = 0.2

@export_group("Wounds")
@export var medium_bleed_damage: float = 1.0
@export var medium_bleed_seconds: float = 30.0
@export var deep_bleed_damage: float = 1.6
@export var deep_bleed_seconds: float = 45.0
@export var embedded_bleed: float = 0.5
@export var pull_out_damage: float = 4.0

@export_group("Impact damage")
@export var vertical_safe: float = 12.5
@export var vertical_lethal: float = 26.0
@export var horizontal_safe: float = 6.5
@export var horizontal_lethal: float = 22.0
@export var impact_exponent: float = 1.5
@export var broken_leg_damage: float = 20.0
@export var broken_leg_seconds: float = 45.0
@export var water_cushion_depth: float = 0.5

@export_group("Statuses")
@export var poison_damage: float = 0.5
@export var radiation_damage: float = 0.25
@export var broken_leg_drain: float = 0.15
@export var bleed_from: float = 12.0
@export var bleed_damage: float = 0.6
@export var bleed_seconds: float = 20.0
@export var seasick_seconds: float = 60.0
@export var seasick_food_drain: float = 0.12
@export var dehydrated_seconds: float = 90.0
@export var dehydrated_water_drain: float = 0.35

@export_group("Air")
@export var max_air: float = 100.0
@export var air_seconds: float = 30.0
@export var air_refill_seconds: float = 4.0
@export var drown_damage: float = 8.0
