class_name Reticle
extends Control
## The hip-fire reticle: a centre dot and four lines that sit on the edge of the
## current hip-fire cone (the simulated spread for this movement), so the lines show
## where hip shots can land. It fades out as the sights come up and while sprinting.

@export var config: HudConfig

var body: PlayerBody
var camera: Camera3D
## Line distance from the centre (pixels) and opacity, as drawn.
var gap_px: float = 0.0
var opacity: float = 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func attach(target: PlayerBody, view_camera: Camera3D) -> void:
	body = target
	camera = view_camera
	advance(1000.0)


func _process(delta: float) -> void:
	if body != null:
		advance(delta)


## Moves the drawn gap and opacity towards the current spread and aim.
func advance(delta: float) -> void:
	var combat: PlayerCombat = body.combat
	var w: WeaponConfig = combat.weapon() if combat != null else null
	var target_gap: float = 0.0
	var target_opacity: float = 1.0
	if w != null:
		var aim: float = combat.aim_at(1.0)
		var spread: float = WeaponSim.hip_spread(w, combat.config, body.state, body.horizontal_speed())
		target_gap = spread_to_pixels(spread * (1.0 - aim))
		target_opacity = 1.0 - smoothstep(0.0, config.reticle_hide_aim, aim)
		if combat.state.is_swapping():
			target_opacity = 0.0
	if body.state.sprint != MovementState.Sprint.NONE:
		target_opacity = 0.0
	var k: float = 1.0 - exp(-config.reticle_rate * delta)
	gap_px = lerpf(gap_px, target_gap, k)
	opacity = lerpf(opacity, target_opacity, k)
	queue_redraw()


## Screen distance from the centre (pixels) of a direction `degrees` off the view axis.
func spread_to_pixels(degrees: float) -> float:
	var half_fov: float = deg_to_rad(camera.fov) * 0.5 if camera != null else deg_to_rad(60.0)
	return tan(deg_to_rad(degrees)) / tan(half_fov) * size.y * 0.5


func _draw() -> void:
	if opacity <= 0.01:
		return
	var h: float = size.y
	var c: Vector2 = size * 0.5
	var color: Color = Color(config.reticle_color, config.reticle_color.a * opacity)
	var outline: Color = Color(config.outline_color, config.outline_color.a * opacity)
	var width: float = maxf(config.line_width * h, 1.0)
	var gap: float = maxf(gap_px, config.min_gap * h)
	var length: float = config.line_length * h
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var a: Vector2 = c + dir * gap
		var b: Vector2 = c + dir * (gap + length)
		draw_line(a - dir, b + dir, outline, width + 2.0)
		draw_line(a, b, color, width)
	var r: float = maxf(config.dot_radius * h, 1.0)
	draw_circle(c, r + 1.0, outline)
	draw_circle(c, r, color)
