class_name ImpactStyle
extends Resource
## How bullets look and sound hitting one surface (SurfaceConfig.id), or flesh.

@export var surface_id: StringName = &""
## Dust colour (for flesh: the burst colour).
@export var puff_color: Color = Color.WHITE
## Chips thrown off (EffectsConfig.debris) and their colour.
@export var debris: bool = false
@export var debris_color: Color = Color.WHITE
## Sparks (EffectsConfig.sparks).
@export var sparks: bool = false
## Bullet hole tint; holes are only left when leaves_hole is on.
@export var leaves_hole: bool = false
@export var hole_color: Color = Color.BLACK
@export var sound: AudioStream
