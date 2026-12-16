class_name HitMarker
extends Control
## Confirms the local player's hits: an X at the centre, drawn on the first frame
## after the tick that confirmed the hit. Every hit punches it in from larger, so a
## burst of hits reads as a rhythm; headshots and kills have their own colours, and
## kills a larger mark that spins in.

enum Kind { NONE, BODY, HEAD, KILL }

@export var config: HudConfig

## The mark showing now and its age (seconds).
var kind: Kind = Kind.NONE
var age: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func attach(combat: PlayerCombat) -> void:
	combat.hit_confirmed.connect(show_hit)


func show_hit(info: DamageInfo) -> void:
	var next: Kind = Kind.BODY
	if info.killed:
		next = Kind.KILL
	elif info.zone == HitZone.HEAD:
		next = Kind.HEAD
	# A kill stays on screen over the hits that follow it in the same burst.
	if kind == Kind.KILL and next != Kind.KILL and age < config.hit_time:
		return
	kind = next
	age = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if kind == Kind.NONE:
		return
	age += delta
	if age >= config.hit_time:
		kind = Kind.NONE
	queue_redraw()


## Size multiplier of the mark now: the pop settling to 1 (times kill_scale for kills).
func current_scale() -> float:
	var settle: float = clampf(age / maxf(config.hit_pop_time, 1e-3), 0.0, 1.0)
	var pop: float = lerpf(maxf(config.hit_pop_scale, 1.0), 1.0, 1.0 - pow(1.0 - settle, 3.0))
	return pop * (config.kill_scale if kind == Kind.KILL else 1.0)


## Rotation of the mark now (radians): kills spin in, settling with the pop.
func current_spin() -> float:
	if kind != Kind.KILL:
		return 0.0
	var settle: float = clampf(age / maxf(config.hit_pop_time, 1e-3), 0.0, 1.0)
	return deg_to_rad(config.kill_spin_deg) * pow(1.0 - settle, 3.0)


func _draw() -> void:
	if kind == Kind.NONE:
		return
	var h: float = size.y
	var c: Vector2 = size * 0.5
	var color: Color = config.hit_color
	match kind:
		Kind.HEAD:
			color = config.head_color
		Kind.KILL:
			color = config.kill_color
	var scale_by: float = current_scale()
	var fade: float = 1.0 - smoothstep(0.5, 1.0, age / config.hit_time)
	color.a *= fade
	var gap: float = config.hit_gap * h * scale_by
	var length: float = config.hit_size * h * scale_by
	var width: float = maxf(config.hit_width * h * sqrt(scale_by), 1.0)
	var shadow: Color = Color(0, 0, 0, 0.6 * fade)
	var spin: float = current_spin()
	for dir: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var d: Vector2 = dir.normalized().rotated(spin)
		draw_line(c + d * gap, c + d * (gap + length), shadow, width + 2.0)
		draw_line(c + d * gap, c + d * (gap + length), color, width)
