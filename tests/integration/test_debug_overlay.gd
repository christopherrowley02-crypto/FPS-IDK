extends TestCase
## Drives the live DebugOverlay autoload through real input events.

var _overlay: CanvasLayer
var _was_visible: bool


func before_all() -> void:
	_overlay = get_tree().root.get_node(^"DebugOverlay") as CanvasLayer


func before_each() -> void:
	_was_visible = _overlay.call(&"is_overlay_visible")
	_overlay.call(&"set_overlay_visible", true)


func after_each() -> void:
	_overlay.call(&"set_overlay_visible", _was_visible)
	_overlay.call(&"clear_line", "test")


func _key_f3(pressed: bool) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_F3
	ev.pressed = pressed
	return ev


func test_visible_by_default_in_debug_builds() -> void:
	assert_true(OS.is_debug_build(), "tests run on a debug build")
	assert_eq(_overlay.layer, 128, "draws above game UI")
	assert_eq(_overlay.process_mode, Node.PROCESS_MODE_ALWAYS, "keeps updating while paused")


func test_f3_toggles() -> void:
	Input.parse_input_event(_key_f3(true))
	Input.parse_input_event(_key_f3(false))
	await wait_frames(2)
	assert_false(_overlay.call(&"is_overlay_visible"), "first F3 hides")
	Input.parse_input_event(_key_f3(true))
	Input.parse_input_event(_key_f3(false))
	await wait_frames(2)
	assert_true(_overlay.call(&"is_overlay_visible"), "second F3 shows")


## Touch events arrive in window pixels; build them from a point in canvas space.
func _touch(index: int, canvas_fraction: Vector2, pressed: bool) -> InputEventScreenTouch:
	var canvas_pos: Vector2 = get_viewport().get_visible_rect().size * canvas_fraction
	var ev: InputEventScreenTouch = InputEventScreenTouch.new()
	ev.index = index
	ev.position = get_viewport().get_final_transform() * canvas_pos
	ev.pressed = pressed
	return ev


func test_touch_hold_in_top_strip_toggles() -> void:
	Input.parse_input_event(_touch(0, Vector2(0.5, 0.02), true))
	await wait_frames(2)
	_overlay.call(&"advance_touch_hold", 0.5)
	assert_true(_overlay.call(&"is_overlay_visible"), "not yet: hold is 0.8 s")
	_overlay.call(&"advance_touch_hold", 0.35)
	assert_false(_overlay.call(&"is_overlay_visible"), "toggled after holding 0.8 s")
	Input.parse_input_event(_touch(0, Vector2(0.5, 0.02), false))
	await wait_frames(2)
	_overlay.call(&"advance_touch_hold", 2.0)
	assert_false(_overlay.call(&"is_overlay_visible"), "one hold toggles exactly once")


func test_touch_outside_strip_or_released_early_does_nothing() -> void:
	Input.parse_input_event(_touch(1, Vector2(0.5, 0.5), true))
	await wait_frames(2)
	_overlay.call(&"advance_touch_hold", 2.0)
	assert_true(_overlay.call(&"is_overlay_visible"), "a touch mid-screen must not toggle")
	Input.parse_input_event(_touch(1, Vector2(0.5, 0.5), false))
	await wait_frames(1)
	# Pressed in the strip but released before the hold completes.
	Input.parse_input_event(_touch(2, Vector2(0.5, 0.01), true))
	await wait_frames(2)
	_overlay.call(&"advance_touch_hold", 0.3)
	Input.parse_input_event(_touch(2, Vector2(0.5, 0.01), false))
	await wait_frames(2)
	_overlay.call(&"advance_touch_hold", 1.0)
	assert_true(_overlay.call(&"is_overlay_visible"), "an early release cancels the hold")


func test_shows_live_stats_and_custom_lines() -> void:
	_overlay.call(&"set_line", "test", "hello overlay")
	await wait_physics_ticks(5)
	_overlay.call(&"refresh_now")
	var text: String = _overlay.call(&"displayed_text")
	assert_has(text, "hello overlay")
	assert_has(text, "draw ")
	assert_has(text, "/200")
	assert_has(text, "net offline")
	assert_has(text, "interp on")
	assert_has(text, "Godot 4.")
	_overlay.call(&"clear_line", "test")
	_overlay.call(&"refresh_now")
	assert_false((_overlay.call(&"displayed_text") as String).contains("hello overlay"))


func test_measures_the_physics_tick_rate() -> void:
	# Headless runs uncapped, so ticks track wall-clock time; allow a small margin.
	await get_tree().create_timer(2.2).timeout
	assert_between(_overlay.call(&"measured_tick_hz"), 57.0, 63.0, "measured tick ~60 Hz")


func test_overlay_never_blocks_input() -> void:
	var panel: Control = _overlay.get_node(^"Panel") as Control
	var label: Control = _overlay.get_node(^"Panel/Text") as Control
	assert_eq(panel.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(label.mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_panel_steps_aside_while_a_full_screen_menu_is_shown() -> void:
	var panel: Control = _overlay.get_node(^"Panel") as Control
	var menu: Control = Control.new()
	menu.add_to_group(_overlay.get(&"STEP_ASIDE_GROUP"))
	add_child(menu)
	await wait_frames(2)
	assert_false(panel.visible, "hidden under an open menu")
	assert_false((_overlay.call(&"panel_rect") as Rect2).has_area(), "nothing for HUD panels to avoid")
	assert_true(_overlay.call(&"is_overlay_visible"), "the F3 setting itself is unchanged")
	menu.hide()
	await wait_frames(2)
	assert_true(panel.visible, "back once the menu closes")
	menu.free()
