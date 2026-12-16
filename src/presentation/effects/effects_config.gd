class_name EffectsConfig
extends Resource
## Pooled shot effects: bullet holes, tracers, impact bursts (dust, chips, sparks,
## body hits), other shooters' muzzle flashes, impact sounds and how bodies react to
## hits. Values in res://data/presentation/effects.tres.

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

@export_group("Impact bursts")
## Dust where a bullet lands, tinted by the surface (ImpactStyle.puff_color); it
## blooms outward as it fades.
@export var dust: ParticleBurst
## Chips thrown off surfaces whose style has debris (concrete, wood).
@export var debris: ParticleBurst
## Glowing sparks off surfaces whose style has sparks (metal).
@export var sparks: ParticleBurst
## A brief glint where any bullet strikes a surface, so a hit reads even when the dust
## matches the surface.
@export var impact_flash: ParticleBurst

@export_group("Body hits")
## A spray out of the far side of a hit body, and heavier drops that fall.
@export var body_mist: ParticleBurst
@export var body_drops: ParticleBurst
## Headshot bursts are this much bigger.
@export var head_burst_scale: float = 0.0

@export_group("Other shooters' muzzle flashes")
@export var flash_pool: int = 0
@export var flash_time: float = 0.0
@export var flash_size: float = 0.0

@export_group("Placeholder bodies (HumanoidProxy)")
@export var body_color: Color = Color.WHITE
@export var head_color: Color = Color.WHITE
@export var hit_flash_color: Color = Color.WHITE
@export var hit_flash_time: float = 0.0

@export_group("Hit reactions (HitReaction)")
## Push along the shot (m/s per 100 damage) and rock back (degrees per second per
## 100 damage); headshots rock this much more.
@export var flinch_push: float = 0.0
@export var flinch_lean_deg: float = 0.0
@export var flinch_head_lean_scale: float = 0.0
## The spring that brings the body back (1/s², 1/s).
@export var flinch_stiffness: float = 0.0
@export var flinch_damping: float = 0.0
## Caps, so a burst of hits never moves the body far from its hit zones.
@export var flinch_max_push: float = 0.0
@export var flinch_max_lean_deg: float = 0.0
## Seconds a killed body takes to hit the ground, how far over it goes (degrees),
## and the bounce as it lands (share of the fall, seconds).
@export var fall_time: float = 0.0
@export var fall_angle_deg: float = 0.0
@export var fall_bounce: float = 0.0
@export var fall_bounce_time: float = 0.0

@export_group("Impact sounds")
@export var impact_voices: int = 0
@export var impact_volume_db: float = 0.0
@export var impact_unit_size: float = 0.0


func style_for(surface_id: StringName) -> ImpactStyle:
	for s: ImpactStyle in styles:
		if s.surface_id == surface_id:
			return s
	return default_style
