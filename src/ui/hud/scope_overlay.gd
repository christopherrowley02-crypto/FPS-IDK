class_name ScopeOverlay
extends Control
## The scope picture for scoped weapons once aimed: everything outside the lens is
## masked, with fine crosshairs through the centre (where the bullet goes) and a soft
## shadow inside the rim. Scoping in, the screen dims as the rifle meets the eye and
## the lens opens out to full size, so the switch from the rifle to the scope never
## pops.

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
	if visible:
		queue_redraw()


## How far the scope has come in (0..1).
func amount() -> float:
	return view_model.scope_amount if view_model != null else 0.0


## Darkness laid over the whole picture now (0..1).
func blink() -> float:
	var t: float = clampf(amount() / maxf(config.scope_blink_share, 1e-3), 0.0, 1.0)
	return config.scope_blink_alpha * (1.0 - smoothstep(0.0, 1.0, t))


## Lens radius now, as a share of the full radius.
func opening() -> float:
	var t: float = clampf(amount() / maxf(config.scope_open_share, 1e-3), 0.0, 1.0)
	return lerpf(config.scope_open_scale, 1.0, 1.0 - pow(1.0 - t, 3.0))


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = config.scope_radius * size.y * opening()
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
	# Rim shadow: rings fading inwards.
	var rings: int = 8
	var edge: float = config.scope_edge_width * r
	for i: int in rings:
		var k: float = float(i) / rings
		var shade: Color = config.scope_mask_color
		shade.a = config.scope_edge_alpha * pow(1.0 - k, 2.0)
		draw_arc(c, r - edge * (k + 0.5 / rings), 0.0, TAU, 96, shade, edge / rings + 1.0, true)
	var w: float = maxf(config.scope_line_width * size.y, 1.0)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), config.scope_line_color, w)
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), config.scope_line_color, w)
	draw_arc(c, r, 0.0, TAU, 96, config.scope_line_color, w * 3.0, true)
	var dim: float = blink()
	if dim > 0.0:
		var cover: Color = config.scope_mask_color
		cover.a = dim
		draw_rect(Rect2(Vector2.ZERO, size), cover)
