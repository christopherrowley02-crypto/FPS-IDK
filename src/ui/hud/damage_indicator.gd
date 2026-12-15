class_name DamageIndicator
extends Control
## Shows where damage came from: an arc around the centre pointing at each recent
## attacker (turning with the view), and a brief red flash at the screen edges.

@export var config: HudConfig

var body: PlayerBody
var view: LocalInputCollector
## Recent hits: source position and age (seconds).
var sources: Array[Vector3] = []
var ages: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func attach(target: PlayerBody, health: Health, input: LocalInputCollector) -> void:
	body = target
	view = input
	health.damaged.connect(_on_damaged)
	health.restored.connect(clear)


func clear() -> void:
	sources.clear()
	ages.clear()
	queue_redraw()


## Screen angle (radians, 0 = right, PI/2 = down) of the arc for damage from
## `source` to a player at `pos` looking along `yaw`.
static func screen_angle(pos: Vector3, yaw: float, source: Vector3) -> float:
	var to: Vector3 = source - pos
	var relative: float = angle_difference(yaw, atan2(-to.x, -to.z))
	return atan2(-cos(relative), -sin(relative))


func _on_damaged(info: DamageInfo) -> void:
	sources.append(info.source_position)
	ages.append(0.0)
	queue_redraw()


func _process(delta: float) -> void:
	if sources.is_empty():
		return
	for i: int in range(sources.size() - 1, -1, -1):
		ages[i] += delta
		if ages[i] >= config.damage_time:
			sources.remove_at(i)
			ages.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if sources.is_empty() or body == null:
		return
	var h: float = size.y
	var c: Vector2 = size * 0.5
	var yaw: float = view.yaw if view != null else body.state.yaw
	var newest: float = config.damage_time
	for i: int in sources.size():
		var fade: float = 1.0 - ages[i] / config.damage_time
		newest = minf(newest, ages[i])
		var angle: float = screen_angle(body.global_position, yaw, sources[i])
		var half: float = deg_to_rad(config.damage_arc_deg) * 0.5
		var color: Color = Color(config.damage_color, config.damage_color.a * fade)
		draw_arc(c, config.damage_radius * h, angle - half, angle + half, 24, color, config.damage_width * h, true)
	var flash: float = config.damage_flash_alpha * (1.0 - smoothstep(0.0, 0.35, newest))
	if flash > 0.01:
		var edge: float = h * 0.06
		var red: Color = Color(config.damage_color, flash)
		var clear_red: Color = Color(config.damage_color, 0.0)
		_edge(Rect2(0, 0, size.x, edge), red, clear_red, true)
		_edge(Rect2(0, size.y - edge, size.x, edge), clear_red, red, true)
		_edge(Rect2(0, 0, edge, size.y), red, clear_red, false)
		_edge(Rect2(size.x - edge, 0, edge, size.y), clear_red, red, false)


## A rectangle fading from `from` to `to` downwards (vertical) or rightwards.
func _edge(r: Rect2, from: Color, to: Color, vertical: bool) -> void:
	var points: PackedVector2Array = PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0),
			r.end, r.position + Vector2(0, r.size.y)])
	var colors: PackedColorArray = PackedColorArray([from, to, to, from]) if not vertical \
			else PackedColorArray([from, from, to, to])
	draw_polygon(points, colors)
