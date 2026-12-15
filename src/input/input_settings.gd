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

@export_group("Mouse")
## Degrees of turn per screen pixel of mouse movement (not scaled by window size).
@export var mouse_degrees_per_pixel: float = 0.0
@export var mouse_ads_multiplier: float = 0.0

@export_group("Touch")
## Degrees of turn for a look drag across the full screen height.
@export var touch_degrees_per_screen_height: float = 0.0
@export var touch_ads_multiplier: float = 0.0
@export var touch_fire_mode: TouchFireMode = TouchFireMode.MANUAL
## Show the optional second fire button on the left.
@export var touch_left_fire: bool = false

@export_group("Gyro")
@export var gyro_mode: GyroMode = GyroMode.OFF
## Multiplier on the phone's real rotation: 1 turns the view as far as the phone turned.
@export var gyro_sensitivity: float = 0.0
@export var gyro_ads_multiplier: float = 0.0

@export_group("Controller")
## Turn rate at full right-stick deflection, degrees per second (horizontal, vertical).
@export var stick_yaw_speed_deg: float = 0.0
@export var stick_pitch_speed_deg: float = 0.0
@export var controller_ads_multiplier: float = 0.0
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

@export_group("General")
@export var invert_y: bool = false
## Looking up or down stops at this angle from level.
@export_range(0.0, 89.9) var max_pitch_deg: float = 0.0
## A second sprint press within this many seconds asks for a tactical sprint (keyboard).
@export var double_tap_window: float = 0.0
