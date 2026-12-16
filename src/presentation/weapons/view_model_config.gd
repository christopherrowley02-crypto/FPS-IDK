class_name ViewModelConfig
extends Resource
## First-person weapon feel shared by every gun: sway, bob, tilt, poses and springs.
## Values in res://data/presentation/view_model.tres.

## Visuals for every weapon that can be held.
@export var weapons: Array[WeaponVisuals] = []

@export_group("Kick spring")
## Spring pulling the kick back to rest (1/s²) and its damping (1/s).
@export var spring_stiffness: float = 0.0
@export var spring_damping: float = 0.0

@export_group("Aiming down sights")
## The path the weapon takes to the eye: an extra offset (metres) and turn (degrees)
## at the middle of the move, none at either end, so it swings in on an arc.
@export var ads_arc_position: Vector3 = Vector3.ZERO
@export var ads_arc_rotation_deg: Vector3 = Vector3.ZERO
## Kick spring impulse when the sights reach the eye, so the weapon seats (m/s, deg/s).
@export var ads_settle_kick: Vector3 = Vector3.ZERO
@export var ads_settle_kick_rotation_deg: Vector3 = Vector3.ZERO

@export_group("Look sway")
## Model lag per degree per second of look (degrees), its cap and smoothing (1/s).
@export var look_sway_per_dps: float = 0.0
@export var look_sway_max_deg: float = 0.0
@export var look_sway_rate: float = 0.0
## Share of look sway, bob and tilt left when fully aimed.
@export var ads_motion_scale: float = 0.0

@export_group("Bob")
## Bob size (metres) at bob_full_speed; cycles per metre walked.
@export var bob_amount: Vector2 = Vector2.ZERO
@export var bob_full_speed: float = 0.0
@export var bob_cycles_per_metre: float = 0.0
@export var bob_rate: float = 0.0

@export_group("Tilt and dips")
## Roll towards the strafe direction at full strafe speed (degrees).
@export var strafe_tilt_deg: float = 0.0
@export var strafe_full_speed: float = 0.0
@export var tilt_rate: float = 0.0
## Landing dip (metres per m/s above the minimum, capped) and its recovery (1/s).
@export var landing_min_speed: float = 0.0
@export var landing_dip_per_speed: float = 0.0
@export var landing_max_dip: float = 0.0
@export var landing_recover_rate: float = 0.0

@export_group("Poses")
## Offsets from the hip pose (metres, degrees), blended in at pose_rate (1/s).
@export var sprint_position: Vector3 = Vector3.ZERO
@export var sprint_rotation_deg: Vector3 = Vector3.ZERO
@export var tactical_position: Vector3 = Vector3.ZERO
@export var tactical_rotation_deg: Vector3 = Vector3.ZERO
@export var slide_position: Vector3 = Vector3.ZERO
@export var slide_rotation_deg: Vector3 = Vector3.ZERO
@export var reload_position: Vector3 = Vector3.ZERO
@export var reload_rotation_deg: Vector3 = Vector3.ZERO
@export var lowered_position: Vector3 = Vector3.ZERO
@export var lowered_rotation_deg: Vector3 = Vector3.ZERO
@export var pose_rate: float = 0.0
## Sprint bob is this much larger than walking bob.
@export var sprint_bob_scale: float = 0.0

@export_group("Walls")
## Model length checked against walls; when blocked the model pulls back this far
## per metre of overlap, tilting up, at wall_rate (1/s).
@export var wall_check_length: float = 0.0
@export var wall_pull_position: Vector3 = Vector3.ZERO
@export var wall_pull_rotation_deg: Vector3 = Vector3.ZERO
@export var wall_rate: float = 0.0

@export_group("Muzzle flash")
@export var flash_time: float = 0.0


func visuals_for(weapon_id: StringName) -> WeaponVisuals:
	for v: WeaponVisuals in weapons:
		if v.weapon_id == weapon_id:
			return v
	return null
