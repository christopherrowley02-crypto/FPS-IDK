class_name HitboxLayout
extends Resource
## Hit zone shapes for a standing soldier, metres above the feet. Crouching and sliding
## scale the heights. Values live in res://data/combat/hitboxes.tres.

@export_group("Head")
@export var head_center_y: float = 0.0
@export var head_radius: float = 0.0
@export_group("Torso (box, includes the hips)")
@export var torso_bottom_y: float = 0.0
@export var torso_top_y: float = 0.0
## Width (x) and depth (z).
@export var torso_size: Vector2 = Vector2.ZERO
@export_group("Arms (capsules at the sides)")
@export var arm_offset_x: float = 0.0
@export var arm_bottom_y: float = 0.0
@export var arm_top_y: float = 0.0
@export var arm_radius: float = 0.0
@export_group("Legs (capsules from the floor)")
@export var leg_offset_x: float = 0.0
@export var leg_top_y: float = 0.0
@export var leg_radius: float = 0.0
