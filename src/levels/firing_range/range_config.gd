class_name RangeConfig
extends Resource
## Firing range rules. Values in res://data/levels/firing_range.tres.

## Seconds a killed target stays down before it stands up again with full health.
@export var target_reset_time: float = 0.0
## The moving target's speed (m/s) and how far it travels each way (m).
@export var mover_speed: float = 0.0
@export var mover_span: float = 0.0

@export_group("Return fire (sentry)")
@export var sentry_weapon: WeaponConfig
## Seconds of fire, then of pause, in each burst cycle.
@export var sentry_burst_time: float = 0.0
@export var sentry_pause_time: float = 0.0
## Seconds after it first sees the player before it opens fire.
@export var sentry_reaction_time: float = 0.0
## Random aim error per burst (standard deviation, degrees) and the height it aims
## at on the player (metres above the feet).
@export var sentry_aim_error_deg: float = 0.0
@export var sentry_aim_height: float = 0.0
