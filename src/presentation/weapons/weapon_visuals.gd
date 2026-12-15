class_name WeaponVisuals
extends Resource
## How one weapon looks, sounds and kicks in first person. Presentation only: the
## weapon's behaviour lives in its WeaponConfig. Values in res://data/weapons/visuals/.

## WeaponConfig.id this belongs to.
@export var weapon_id: StringName = &""
## First-person model: root Node3D facing -Z with "Sight" and "Muzzle" Marker3Ds and
## a "Magazine" Node3D.
@export var view_scene: PackedScene

@export_group("Pose")
## Model position and rotation from the eye at the hip (metres, degrees).
@export var hip_position: Vector3 = Vector3.ZERO
@export var hip_rotation_deg: Vector3 = Vector3.ZERO
## How far in front of the eye the sight sits when fully aimed (metres).
@export var ads_eye_distance: float = 0.0
## Scoped weapons hide the model and show the scope once aim passes scope_from_aim,
## and only then zoom (the model would otherwise swell with the zoom).
@export var scope_overlay: bool = false
@export_range(0.0, 1.0) var scope_from_aim: float = 1.0
## How far the magazine drops out during a reload (metres).
@export var magazine_drop: float = 0.0

@export_group("Kick per shot")
## Spring impulses per shot: back (m/s), pitch up (deg/s), random yaw and roll (± deg/s).
@export var kick_back: float = 0.0
@export var kick_pitch: float = 0.0
@export var kick_yaw: float = 0.0
@export var kick_roll: float = 0.0
## Share of the kick left when fully aimed.
@export var ads_kick_scale: float = 1.0
## Camera roll per shot (± degrees), on top of the simulated recoil the camera shows.
@export var camera_roll_deg: float = 0.0
## Muzzle flash size (metres).
@export var flash_size: float = 0.0
## Controller rumble per shot: Vector3(weak motor, strong motor, seconds).
@export var shot_rumble: Vector3 = Vector3.ZERO

@export_group("Sounds")
@export var shot_sound: AudioStream
## Bolt-action cycle after each shot, and its delay.
@export var bolt_sound: AudioStream
@export var bolt_delay: float = 0.0
@export var mag_out_sound: AudioStream
@export var mag_in_sound: AudioStream
@export var raise_sound: AudioStream
@export var dry_fire_sound: AudioStream


## 0..1: how far the zoom (and the scope) has come in for a weapon aim of `aim`.
func zoom_weight(aim: float) -> float:
	if scope_overlay:
		return smoothstep(scope_from_aim, 1.0, aim)
	return smoothstep(0.0, 1.0, aim)


## True when the model is hidden behind the scope.
func scoped(aim: float) -> bool:
	return scope_overlay and aim > scope_from_aim
