class_name InputSettings
extends Resource
## Player-adjustable input settings (SPEC §8). Defaults live in
## res://data/input/input_settings.tres; script defaults are neutral (zero / off).

enum ResponseCurve { LINEAR, STANDARD, DYNAMIC }
enum GyroMode { OFF, ADS_ONLY, ALWAYS }
## Touch firing (SPEC §8): the fire button fires; the fire button also aims down
## sights while held; or the weapon fires by itself while an enemy is under the
## crosshair (the fire buttons still work).
enum TouchFireMode { MANUAL, ADS_ON_FIRE, AUTO }

## Sensitivities are 1–100 scales (LookTuning maps them onto speeds: 50 is the base,
## +25 doubles). ADS values are the percent of hip sensitivity used while aiming.

@export_group("Mouse")
@export_range(1, 100) var mouse_sens_h: int = 0
@export_range(1, 100) var mouse_sens_v: int = 0
@export_range(1, 100) var mouse_ads: int = 0

@export_group("Touch")
@export_range(1, 100) var touch_sens_h: int = 0
@export_range(1, 100) var touch_sens_v: int = 0
@export_range(1, 100) var touch_ads: int = 0
## Extra turn for fast swipes, 0 (off) to 100.
@export_range(0, 100) var touch_acceleration: int = 0
@export var touch_fire_mode: TouchFireMode = TouchFireMode.MANUAL
## Show the optional second fire button on the left.
@export var touch_left_fire: bool = false

@export_group("Gyro")
@export var gyro_mode: GyroMode = GyroMode.OFF
@export_range(1, 100) var gyro_sens_h: int = 0
@export_range(1, 100) var gyro_sens_v: int = 0
@export_range(1, 100) var gyro_ads: int = 0

@export_group("Controller")
@export_range(1, 100) var stick_sens_h: int = 0
@export_range(1, 100) var stick_sens_v: int = 0
@export_range(1, 100) var stick_ads: int = 0
## Extra turn speed that builds while the stick is held fully sideways, 0 (off) to 100.
@export_range(0, 100) var stick_acceleration: int = 0
## Seconds for stick acceleration to build to full.
@export_range(0.1, 1.0) var stick_accel_ramp_time: float = 0.0
@export var look_curve: ResponseCurve = ResponseCurve.LINEAR
## Radial deadzones: deflection at or below `inner` reads as zero; deflection at or
## above `outer` reads as full.
@export_range(0.0, 1.0) var move_inner_deadzone: float = 0.0
@export_range(0.0, 1.0) var move_outer_deadzone: float = 0.0
@export_range(0.0, 1.0) var look_inner_deadzone: float = 0.0
@export_range(0.0, 1.0) var look_outer_deadzone: float = 0.0
## Trigger travel at which a trigger-bound action (ADS) counts as pressed.
@export_range(0.0, 1.0) var trigger_threshold: float = 0.0
@export var vibration_enabled: bool = false
@export_range(0.0, 1.0) var vibration_strength: float = 0.0

@export_group("Zoom")
## Percent of ADS sensitivity for optics below LookTuning.high_zoom_from (iron sights)
## and at or above it (scopes).
@export_range(1, 100) var zoom_low: int = 0
@export_range(1, 100) var zoom_high: int = 0

@export_group("General")
@export var invert_y: bool = false
## Looking up or down stops at this angle from level.
@export_range(0.0, 89.9) var max_pitch_deg: float = 0.0
## A second sprint press within this many seconds asks for a tactical sprint (keyboard).
@export var double_tap_window: float = 0.0
