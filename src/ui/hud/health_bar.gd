class_name HealthBar
extends Control
## The local player's health, bottom centre inside the safe area: a bar with the
## number beside it.
## Health does not regenerate within a round (SPEC §4).

@export var config: HudConfig

var health: Health


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func attach(target: Health) -> void:
	health = target
	health.damaged.connect(func(_info: DamageInfo) -> void: queue_redraw())
	health.restored.connect(queue_redraw)
	queue_redraw()


## The number shown.
func text() -> String:
	return str(ceili(health.current)) if health != null else ""


func _draw() -> void:
	if health == null:
		return
	var safe: Rect2 = SafeArea.rect(self)
	var h: float = safe.size.y
	var m: float = config.margin * h
	var bar: Vector2 = config.health_bar_size * h
	var origin: Vector2 = Vector2(safe.get_center().x - bar.x * 0.5, safe.end.y - m - bar.y)
	var f: float = health.fraction()
	var color: Color = config.health_low_color if f <= config.health_low_fraction else config.health_color
	draw_rect(Rect2(origin - Vector2(2, 2), bar + Vector2(4, 4)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(origin, Vector2(bar.x * f, bar.y)), color)
	var font: Font = get_theme_default_font()
	var font_size: int = maxi(roundi(config.small_font * h), 8)
	var baseline: Vector2 = origin + Vector2(bar.x + m * 0.5, bar.y * 0.5 + font_size * 0.35)
	draw_string_outline(font, baseline, text(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.7))
	draw_string(font, baseline, text(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
