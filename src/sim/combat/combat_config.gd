class_name CombatConfig
extends Resource
## Rules shared by every weapon (SPEC §4). Values live in res://data/combat/combat.tres;
## script defaults are zero so a missing value is obvious.

@export var max_health: float = 0.0
## A reload press is kept this long if the reload cannot start yet (SPEC §3: 100 ms).
@export var reload_buffer_time: float = 0.0
## A semi-auto or bolt-action trigger press made while the weapon cycles is kept this long.
@export var fire_buffer_time: float = 0.0
## Surfaces one bullet may pass through.
@export var max_penetrations: int = 0
## Surface id -> how bullets treat it.
@export var surfaces: Dictionary[StringName, SurfaceConfig] = {}
## Surface for colliders that do not name one.
@export var default_surface: StringName = &""
## Hip-fire movement spread is at its full value at this horizontal speed (m/s).
@export var spread_full_move_speed: float = 0.0
## ADS sway traces a figure of eight: horizontal and vertical frequency, Hz.
@export var sway_frequency_hz: Vector2 = Vector2.ZERO


func surface(id: StringName) -> SurfaceConfig:
	if surfaces.has(id):
		return surfaces[id]
	return surfaces.get(default_surface, null)
