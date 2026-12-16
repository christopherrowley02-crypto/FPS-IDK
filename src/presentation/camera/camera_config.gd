class_name CameraConfig
extends Resource
## First-person camera feel. Values in res://data/camera/camera.tres.

@export_group("Field of view")
## Horizontal FOV on a 16:9 screen. Wider phones see more to the sides (Hor+).
## Aiming zooms by the weapon's ads_zoom over its ads_time (WeaponConfig).
@export_range(0.0, 130.0) var fov_16_9_deg: float = 0.0
## Extra horizontal degrees while sliding, tactical sprinting and sprinting.
@export var slide_fov_add_deg: float = 0.0
@export var tactical_fov_add_deg: float = 0.0
@export var sprint_fov_add_deg: float = 0.0
## How fast FOV pushes blend in and out (1/s, exponential).
@export var fov_blend_rate: float = 0.0

@export_group("Aiming")
## Extra zoom (share, e.g. 0.02 = 2%) the moment the sights seat, easing off at
## ads_zoom_punch_rate (1/s): the lens snaps into focus. 0 = off.
@export var ads_zoom_punch: float = 0.0
@export var ads_zoom_punch_rate: float = 0.0

@export_group("Eye height (1/s, exponential)")
@export var stance_eye_rate: float = 0.0
## Faster drop into a slide: the slide's camera dip.
@export var slide_eye_rate: float = 0.0
## Smoothing of the instant height change when stepping up or down stairs.
@export var step_smooth_rate: float = 0.0

@export_group("Landing dip")
## Landings slower than this (m/s) do not dip the camera.
@export var landing_min_speed: float = 0.0
@export var landing_dip_per_speed: float = 0.0
@export var landing_max_dip: float = 0.0
@export var landing_recover_rate: float = 0.0

@export_group("Shot roll")
## How fast the per-shot camera roll (WeaponVisuals.camera_roll_deg) settles (1/s).
@export var shot_roll_recover_rate: float = 0.0


## Vertical FOV giving fov_16_9_deg horizontally at 16:9.
func vertical_fov_deg(horizontal_deg: float) -> float:
	var half: float = deg_to_rad(horizontal_deg) * 0.5
	return rad_to_deg(2.0 * atan(tan(half) * 9.0 / 16.0))
