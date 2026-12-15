class_name ScopeOverlay
extends Control
## The scope picture for scoped weapons once aimed: everything outside the lens is
## masked, with fine crosshairs through the centre (where the bullet goes).

@export var config: HudConfig

var view_model: ViewModel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func attach(target: ViewModel) -> void:
	view_model = target


func _process(_delta: float) -> void:
	var scoped: bool = view_model != null and view_model.scoped
	if scoped != visible:
		visible = scoped
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = config.scope_radius * size.y
	# Mask: one concave polygon per screen quarter, from the corner to the lens edge.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var points: PackedVector2Array = PackedVector2Array()
			points.append(c + Vector2(sx * c.x, sy * c.y))
			points.append(c + Vector2(0.0, sy * c.y))
			for i: int in 17:
				var a: float = (PI * 0.5) * i / 16.0
				points.append(c + Vector2(sin(a) * sx, cos(a) * sy) * r)
			points.append(c + Vector2(sx * c.x, 0.0))
			draw_colored_polygon(points, config.scope_mask_color)
	var w: float = maxf(config.scope_line_width * size.y, 1.0)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), config.scope_line_color, w)
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), config.scope_line_color, w)
	draw_arc(c, r, 0.0, TAU, 96, config.scope_line_color, w * 3.0, true)
