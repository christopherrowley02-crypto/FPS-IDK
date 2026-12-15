class_name ImpactStyle
extends Resource
## How bullets look and sound hitting one surface (SurfaceConfig.id), or flesh.

@export var surface_id: StringName = &""
@export var puff_color: Color = Color.WHITE
## Bullet hole tint; holes are only left when leaves_hole is on.
@export var leaves_hole: bool = false
@export var hole_color: Color = Color.BLACK
@export var sound: AudioStream
