class_name PerfBudget
extends Resource
## Per-frame performance budgets (SPEC §2). Values live in
## res://data/debug/perf_budget.tres; defaults here are deliberately zero so a
## missing value is obvious rather than silently plausible.

## Frame rate the game must hold on a mid-range phone.
@export_range(0, 240) var target_fps: int = 0
## Maximum draw calls per rendered frame.
@export_range(0, 10000) var max_draw_calls: int = 0
## Maximum visible triangles (primitives) per rendered frame.
@export_range(0, 10000000) var max_visible_primitives: int = 0
## Maximum real-time shadow-casting lights in a scene.
@export_range(0, 16) var max_shadow_casting_lights: int = 0


func frame_time_budget_ms() -> float:
	return 0.0 if target_fps <= 0 else 1000.0 / target_fps


func draw_calls_over(draw_calls: int) -> bool:
	return draw_calls > max_draw_calls


func primitives_over(primitives: int) -> bool:
	return primitives > max_visible_primitives


func shadow_lights_over(lights: int) -> bool:
	return lights > max_shadow_casting_lights
