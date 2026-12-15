extends CanvasLayer
## Global debug overlay (autoload "DebugOverlay"): frame pacing, physics tick,
## render budgets, memory, renderer and network role.
##
## Visible by default in debug builds, hidden in release builds. Toggle with the
## `debug_overlay_toggle` action (F3) or, on touch screens, by holding a finger
## on the top-centre strip for TOUCH_HOLD_S seconds. Other systems may add
## their own lines with set_line()/clear_line(). The panel steps aside while a
## visible node in the STEP_ASIDE_GROUP group (full-screen menus) is open.

signal visibility_changed_to(now_visible: bool)

const REFRESH_INTERVAL_S: float = 0.25
const LIGHT_SCAN_INTERVAL_S: float = 1.0
const TOUCH_HOLD_S: float = 0.8
## Touch hot zone as a fraction of the visible viewport: the top-centre strip.
const TOUCH_ZONE: Rect2 = Rect2(0.35, 0.0, 0.30, 0.08)
const FRAME_WINDOW: int = 120
const EDGE_MARGIN_PX: float = 8.0
## Full-screen menus join this group; the panel hides while one of them is shown.
const STEP_ASIDE_GROUP: StringName = &"hides_debug_overlay"

@export var budget: PerfBudget

var _frame_stats: FrameStats = FrameStats.new(FRAME_WINDOW)
var _extra_lines: Dictionary[String, String] = {}
var _last_frame_us: int = 0
var _refresh_accum_s: float = 0.0
var _light_scan_accum_s: float = LIGHT_SCAN_INTERVAL_S
var _shadow_lights: int = 0
var _tick_count: int = 0
var _tick_window_start_us: int = 0
var _measured_tick_hz: float = 0.0
var _hold_touch_index: int = -1
var _hold_elapsed_s: float = 0.0

@onready var _panel: PanelContainer = $Panel
@onready var _text: RichTextLabel = $Panel/Text


func _ready() -> void:
	assert(budget != null, "DebugOverlay needs a PerfBudget resource")
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = OS.is_debug_build()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	_last_frame_us = Time.get_ticks_usec()
	_tick_window_start_us = _last_frame_us


func _process(_delta: float) -> void:
	# Real (unscaled) wall-clock frame time, independent of Engine.time_scale.
	var now_us: int = Time.get_ticks_usec()
	var frame_s: float = (now_us - _last_frame_us) / 1000000.0
	_last_frame_us = now_us
	_frame_stats.push(frame_s * 1000.0)
	advance_touch_hold(frame_s)
	if not visible:
		return
	_panel.visible = not _menu_shown()
	_light_scan_accum_s += frame_s
	if _light_scan_accum_s >= LIGHT_SCAN_INTERVAL_S:
		_light_scan_accum_s = 0.0
		_shadow_lights = PerfSnapshot.count_shadow_lights(get_tree().root)
	_refresh_accum_s += frame_s
	if _refresh_accum_s >= REFRESH_INTERVAL_S:
		_refresh_accum_s = 0.0
		refresh_now()


func _physics_process(_delta: float) -> void:
	_tick_count += 1
	var now_us: int = Time.get_ticks_usec()
	var window_us: int = now_us - _tick_window_start_us
	if window_us >= 1000000:
		_measured_tick_hz = _tick_count * 1000000.0 / window_us
		_tick_count = 0
		_tick_window_start_us = now_us


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay_toggle"):
		toggle()
		get_viewport().set_input_as_handled()
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if touch.pressed and _hold_touch_index < 0 and is_in_touch_zone(touch.position):
			_hold_touch_index = touch.index
			_hold_elapsed_s = 0.0
		elif not touch.pressed and touch.index == _hold_touch_index:
			_hold_touch_index = -1
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null and drag.index == _hold_touch_index and not is_in_touch_zone(drag.position):
		_hold_touch_index = -1


# --- Public API ----------------------------------------------------------------

func toggle() -> void:
	set_overlay_visible(not visible)


func set_overlay_visible(value: bool) -> void:
	if visible == value:
		return
	visible = value
	if value:
		_light_scan_accum_s = LIGHT_SCAN_INTERVAL_S
		refresh_now()
	visibility_changed_to.emit(value)


func is_overlay_visible() -> bool:
	return visible


## The overlay panel's rect in canvas coordinates, or an empty rect while hidden
## (so HUD panels can keep clear of it).
func panel_rect() -> Rect2:
	return _panel.get_rect() if visible and _panel.visible else Rect2()


func _menu_shown() -> bool:
	for node: Node in get_tree().get_nodes_in_group(STEP_ASIDE_GROUP):
		var item: CanvasItem = node as CanvasItem
		if item != null and item.is_visible_in_tree():
			return true
	return false


## Adds or replaces a named line, e.g. set_line("speed", "6.4 m/s").
func set_line(key: String, text: String) -> void:
	_extra_lines[key] = text


func clear_line(key: String) -> void:
	_extra_lines.erase(key)


func measured_tick_hz() -> float:
	return _measured_tick_hz


func frame_stats() -> FrameStats:
	return _frame_stats


## Plain text currently shown (BBCode stripped).
func displayed_text() -> String:
	return _text.get_parsed_text()


func refresh_now() -> void:
	var snapshot: PerfSnapshot = PerfSnapshot.capture(get_tree(), _frame_stats, _measured_tick_hz, _shadow_lights)
	_text.text = snapshot.to_bbcode(budget, _extra_lines)


func is_in_touch_zone(viewport_position: Vector2) -> bool:
	var size: Vector2 = get_viewport().get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return false
	return TOUCH_ZONE.has_point(viewport_position / size)


## Advances the touch-hold timer; toggles once the hold completes. Called every
## frame with real elapsed seconds (public so tests can drive time directly).
func advance_touch_hold(elapsed_s: float) -> void:
	if _hold_touch_index < 0:
		return
	_hold_elapsed_s += elapsed_s
	if _hold_elapsed_s >= TOUCH_HOLD_S:
		_hold_touch_index = -1
		toggle()


func _apply_safe_area() -> void:
	var offset: Vector2 = Vector2(EDGE_MARGIN_PX, EDGE_MARGIN_PX)
	if OS.has_feature("mobile"):
		# Safe area is in screen pixels; the canvas is stretched, so convert.
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var window_size: Vector2 = Vector2(DisplayServer.window_get_size())
		var canvas_size: Vector2 = get_viewport().get_visible_rect().size
		if window_size.x > 0.0 and window_size.y > 0.0:
			var scale: Vector2 = canvas_size / window_size
			offset = offset.max(Vector2(safe.position) * scale + Vector2(EDGE_MARGIN_PX, EDGE_MARGIN_PX) * 0.5)
	_panel.position = offset
