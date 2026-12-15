class_name EffectsConfig
extends Resource
## Pooled shot effects: bullet holes, tracers, impact puffs, other shooters' muzzle
## flashes and impact sounds. Values in res://data/presentation/effects.tres.

@export var styles: Array[ImpactStyle] = []
## Style for surfaces without one of their own, and for hit zones.
@export var default_style: ImpactStyle
@export var flesh_style: ImpactStyle

@export_group("Bullet holes")
## Holes kept at once (the oldest is reused) and their size (metres).
@export var max_holes: int = 0
@export var hole_size: float = 0.0
## Lift off the surface against z-fighting (metres).
@export var hole_lift: float = 0.0

@export_group("Tracers")
@export var max_tracers: int = 0
## Every Nth shot of a weapon shows a tracer (1 = all).
@export var tracer_every: int = 1
@export var tracer_speed: float = 0.0
@export var tracer_length: float = 0.0
@export var tracer_width: float = 0.0
@export var tracer_color: Color = Color.WHITE
## Shots ending closer than this show no tracer (metres).
@export var tracer_min_distance: float = 0.0

@export_group("Impact puffs")
@export var puff_pool: int = 0
@export var puff_amount: int = 0
@export var puff_lifetime: float = 0.0
@export var puff_size: float = 0.0
@export var puff_speed: Vector2 = Vector2.ZERO
@export var puff_spread_deg: float = 0.0
@export var puff_gravity: float = 0.0

@export_group("Other shooters' muzzle flashes")
@export var flash_pool: int = 0
@export var flash_time: float = 0.0
@export var flash_size: float = 0.0

@export_group("Placeholder bodies (HumanoidProxy)")
@export var body_color: Color = Color.WHITE
@export var head_color: Color = Color.WHITE
@export var hit_flash_color: Color = Color.WHITE
@export var hit_flash_time: float = 0.0
## Seconds a killed body takes to fall.
@export var fall_time: float = 0.0

@export_group("Impact sounds")
@export var impact_voices: int = 0
@export var impact_volume_db: float = 0.0
@export var impact_unit_size: float = 0.0


func style_for(surface_id: StringName) -> ImpactStyle:
	for s: ImpactStyle in styles:
		if s.surface_id == surface_id:
			return s
	return default_style
