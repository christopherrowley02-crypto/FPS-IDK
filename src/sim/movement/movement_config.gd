class_name MovementConfig
extends Resource
## Every movement tunable (SPEC §3). Values live in res://data/movement/movement.tres;
## script defaults are zero so a missing value is obvious, never silently plausible.

@export_group("Speeds (m/s)")
@export var walk_speed: float = 0.0
@export var sprint_speed: float = 0.0
@export var tactical_sprint_speed: float = 0.0
@export var crouch_speed: float = 0.0
## Sprint only while the move input points within this angle of straight ahead.
@export_range(0.0, 90.0) var sprint_max_input_angle_deg: float = 0.0
## Movement speed while aiming down sights, keyed by weapon class
## (&"ar", &"smg", &"lmg", &"marksman", &"sniper", &"shotgun", &"pistol").
@export var ads_speed_by_weapon_class: Dictionary[StringName, float] = {}

@export_group("Tactical sprint (s)")
@export var tactical_sprint_duration: float = 0.0
## Time after a tactical sprint ends before another can start.
@export var tactical_sprint_recharge: float = 0.0

@export_group("Ground and air (m/s²)")
## Rate the ground velocity moves toward the wished velocity. Sets strafe reversal time.
@export var ground_acceleration: float = 0.0
## Rate the ground velocity falls to zero with no move input.
@export var ground_deceleration: float = 0.0
## Rate excess speed (above the current target, e.g. after a slide cancel) bleeds off
## while still moving.
@export var overspeed_deceleration: float = 0.0
@export var air_acceleration: float = 0.0
@export var gravity: float = 0.0

@export_group("Jump")
@export var jump_apex_height: float = 0.0
## Apex multiplier for the 1st, 2nd, 3rd... jump in a chain (last entry repeats).
@export var jump_chain_height_factors: PackedFloat32Array = []
## A jump counts as chained if it starts within this many seconds of landing.
@export var jump_chain_window: float = 0.0

@export_group("Forgiveness (s, m)")
@export var input_buffer_time: float = 0.0
@export var coyote_time: float = 0.0
@export var max_step_height: float = 0.0
@export var mantle_max_height: float = 0.0
## How far ahead of the capsule surface a ledge is searched for.
@export var mantle_reach: float = 0.0
## Mantle duration per metre climbed, and its floor.
@export var mantle_seconds_per_meter: float = 0.0
@export var mantle_min_duration: float = 0.0

@export_group("Slide")
@export var slide_launch_speed: float = 0.0
@export var slide_duration: float = 0.0
@export var slide_end_speed: float = 0.0
## Shape of the eased decay: speed = end + (launch - end) * (1 - (t/T)^exponent).
## 1 is linear; higher keeps the launch speed longer, then eases down to the end.
@export var slide_decay_exponent: float = 0.0
@export var slide_cancel_window: float = 0.0
@export var slide_cooldown: float = 0.0
## Launch-speed multiplier for the 1st, 2nd, 3rd... slide in a chain (last repeats).
@export var slide_chain_factors: PackedFloat32Array = []
## Seconds without sliding after which the chain resets to the first factor.
@export var slide_chain_reset_time: float = 0.0
## Maximum change of slide direction, degrees per second.
@export var slide_steer_rate_deg: float = 0.0
## Fraction of the current slide speed kept when cancelling into a stand.
@export_range(0.0, 1.0) var slide_cancel_speed_keep: float = 0.0

@export_group("Body (m)")
@export var capsule_radius: float = 0.0
@export var stand_height: float = 0.0
@export var crouch_height: float = 0.0
@export var slide_height: float = 0.0
@export var stand_eye_height: float = 0.0
@export var crouch_eye_height: float = 0.0
@export var slide_eye_height: float = 0.0


## Launch velocity that reaches `jump_apex_height * factor` under `gravity`.
func jump_velocity(height_factor: float) -> float:
	return sqrt(2.0 * gravity * jump_apex_height * height_factor)


func ads_speed(weapon_class: StringName) -> float:
	return ads_speed_by_weapon_class.get(weapon_class, walk_speed)


static func chain_factor(factors: PackedFloat32Array, index: int) -> float:
	if factors.is_empty():
		return 1.0
	return factors[clampi(index, 0, factors.size() - 1)]
