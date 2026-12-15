class_name Crosshair
extends Control
## A centre dot. The weapon reticle replaces it in Milestone 2.

@export var radius: float = 2.5


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c: Vector2 = size * 0.5
	draw_circle(c, radius + 1.0, Color(0, 0, 0, 0.5))
	draw_circle(c, radius, Color(1, 1, 1, 0.9))
