class_name LookTuning
extends Resource
## Base look speeds and how the 1–100 sensitivity scales map onto them. Project
## tuning, not a player setting: values live in res://data/input/look_tuning.tres and
## are never saved with the player's settings, so changing a base speed reaches
## everyone. Script defaults are neutral.

@export_group("Scale")
## The value at which a sensitivity scale gives its base speed.
@export var scale_base: int = 0
## Steps on a scale that double (or halve) the speed.
@export var steps_per_doubling: float = 0.0

@export_group("Base speeds (at scale_base)")
## Degrees of turn per screen pixel of mouse movement (not scaled by window size).
@export var mouse_degrees_per_pixel: float = 0.0
## Degrees of turn for a look drag across the full safe-area height.
@export var touch_degrees_per_screen_height: float = 0.0
## Turn rate at full right-stick deflection, degrees per second.
@export var stick_degrees_per_second: float = 0.0
## Multiplier on the phone's real rotation: 1 turns the view as far as the phone turned.
@export var gyro_multiplier: float = 0.0

@export_group("Zoom")
## Optics at or above this zoom use the high-zoom multiplier; below it, the low one.
@export var high_zoom_from: float = 0.0

@export_group("Acceleration")
## Horizontal stick deflection (after deadzone and curve) at which acceleration builds.
@export_range(0.0, 1.0) var stick_accel_threshold: float = 0.0
## Extra turn speed at full acceleration with the setting at 100 (1 = twice as fast).
@export var stick_accel_max_boost: float = 0.0
## Finger speed, in safe-area heights per second, at which touch acceleration is full.
@export var touch_accel_full_speed: float = 0.0
## Extra turn for the fastest swipes with the setting at 100 (1 = twice as far).
@export var touch_accel_max_boost: float = 0.0
## Shortest time over which a look finger's speed is measured, seconds.
@export var touch_speed_window: float = 0.0


## Speed multiplier for a 1–100 sensitivity value: 1 at scale_base, doubling every
## steps_per_doubling steps.
func scale(value: int) -> float:
	return pow(2.0, (value - scale_base) / steps_per_doubling)


## Per-axis multipliers (horizontal, vertical) for two sensitivity values.
func scales(horizontal: int, vertical: int) -> Vector2:
	return Vector2(scale(horizontal), scale(vertical))
