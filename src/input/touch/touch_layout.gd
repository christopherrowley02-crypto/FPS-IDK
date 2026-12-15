class_name TouchLayout
extends Resource
## Where the touch controls sit. Positions are fractions of the safe area (0..1);
## sizes are fractions of the safe area's height, so the layout holds on any aspect
## ratio. The HUD editor (Milestone 8) will save edited copies of this resource.

## Region where a new touch spawns the floating move stick.
@export var stick_zone: Rect2 = Rect2()
## Stick radius: the distance for full deflection.
@export var stick_radius: float = 0.0
## Pushing this many stick radii above the stick's centre engages sprint lock.
@export var sprint_lock_distance: float = 0.0
## Pulling the stick this far down (fraction of full deflection) releases sprint lock.
@export var sprint_unlock_pull: float = 0.0
## Touches right of this fraction of the width (and not on a button) look around.
@export var look_zone_min_x: float = 0.0
## Action -> Vector3(x, y, radius) of a round button.
@export var buttons: Dictionary[StringName, Vector3] = {}
## Touches this much beyond a button's radius still hit it (thumbs are wide).
@export var button_hit_slop: float = 0.0
@export_range(0.0, 1.0) var opacity: float = 0.0
