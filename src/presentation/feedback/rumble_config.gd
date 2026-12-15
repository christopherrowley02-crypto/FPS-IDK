class_name RumbleConfig
extends Resource
## Controller vibration for movement events. Values in res://data/feedback/rumble.tres.
## Each effect is (weak motor, strong motor, seconds) before the player's strength setting.

## Landings slower than this (m/s) do not rumble.
@export var landing_min_speed: float = 0.0
## Strong-motor strength per m/s above landing_min_speed, and its cap.
@export var landing_strength_per_speed: float = 0.0
@export var landing_max_strength: float = 0.0
## Weak-motor strength as a share of the strong motor's on landings.
@export var landing_weak_share: float = 0.0
@export var landing_duration: float = 0.0
@export var slide: Vector3 = Vector3.ZERO
@export var mantle: Vector3 = Vector3.ZERO
@export var tactical_sprint: Vector3 = Vector3.ZERO
## Taking damage. Each weapon's shot rumble is in its WeaponVisuals.
@export var hurt: Vector3 = Vector3.ZERO


## Vector3(weak, strong, seconds) for a landing at `impact_speed`, or zero.
func landing(impact_speed: float) -> Vector3:
	if impact_speed <= landing_min_speed:
		return Vector3.ZERO
	var strong: float = minf((impact_speed - landing_min_speed) * landing_strength_per_speed, landing_max_strength)
	return Vector3(strong * landing_weak_share, strong, landing_duration)
