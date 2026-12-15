extends TestCase
## Touch HUD, driven through Godot's real input path (events in window pixels):
## floating stick, sprint lock, tactical flick, look area, buttons, multi-touch,
## menus blocking touches, and hiding when a controller is used.

const COLLECTOR_SCENE: PackedScene = preload("res://src/input/local_input_collector.tscn")
const TOUCH_SCENE: PackedScene = preload("res://src/input/touch/touch_controls.tscn")

var _c: LocalInputCollector
var _t: TouchControls
var _body: PlayerBody
var _tick: int = 0


func before_each() -> void:
	_c = COLLECTOR_SCENE.instantiate() as LocalInputCollector
	add_child(_c)
	_body = (load("res://src/sim/player/player_body.tscn") as PackedScene).instantiate() as PlayerBody
	_c.body = _body
	_t = TOUCH_SCENE.instantiate() as TouchControls
	_t.collector = _c
	add_child(_t)
	await wait_frames(2)


func after_each() -> void:
	# Lift any finger still down so the next test starts clean.
	for i: int in 4:
		var up: InputEventScreenTouch = InputEventScreenTouch.new()
		up.index = i
		up.pressed = false
		Input.parse_input_event(up)
	await wait_frames(2)
	_t.free()
	_c.free()
	_body.free()


func _window(canvas_pos: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * canvas_pos


func _down(index: int, pos: Vector2) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.pressed = true
	e.position = _window(pos)
	Input.parse_input_event(e)


func _up(index: int, pos: Vector2) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.pressed = false
	e.position = _window(pos)
	Input.parse_input_event(e)


func _drag(index: int, from: Vector2, to: Vector2) -> void:
	var e: InputEventScreenDrag = InputEventScreenDrag.new()
	e.index = index
	e.position = _window(to)
	var rel: Vector2 = get_viewport().get_final_transform().basis_xform(to - from)
	e.relative = rel
	e.screen_relative = rel
	Input.parse_input_event(e)


func _flush() -> void:
	await wait_frames(2)


func _stick_start() -> Vector2:
	return _t.safe_rect().position + _t.safe_rect().size * Vector2(0.2, 0.75)


func _look_start() -> Vector2:
	return _t.safe_rect().position + _t.safe_rect().size * Vector2(0.6, 0.25)


func _cmd() -> PlayerInput:
	_tick += 1
	return _c.build_command(_tick)


func test_floating_stick_moves_from_where_the_thumb_lands() -> void:
	var p: Vector2 = _stick_start()
	var r: float = _t.stick_radius_px()
	_down(0, p)
	await _flush()
	assert_eq(_t.source.move, Vector2.ZERO, "centred where the thumb landed")
	_drag(0, p, p + Vector2(r, 0))
	await _flush()
	assert_near(_t.source.move.x, 1.0, 1e-4, "full right")
	_drag(0, p + Vector2(r, 0), p + Vector2(0, -r * 0.5))
	await _flush()
	assert_near(_t.source.move.y, 0.5, 1e-4, "half forward")
	assert_near(_t.source.move.x, 0.0, 1e-4)
	_up(0, p)
	await _flush()
	assert_eq(_t.source.move, Vector2.ZERO, "released")


func test_push_up_engages_sprint_lock_that_survives_lifting_the_thumb() -> void:
	var p: Vector2 = _stick_start()
	var r: float = _t.stick_radius_px()
	_down(0, p)
	_drag(0, p, p + Vector2(0, -r * (_t.touch_layout.sprint_lock_distance + 0.1)))
	await _flush()
	assert_true(_t.sprint_locked, "pushed past the lock marker")
	assert_eq(_cmd().buttons & PlayerInput.SPRINT, PlayerInput.SPRINT)
	_up(0, p)
	await _flush()
	assert_true(_t.sprint_locked, "still locked with the thumb lifted")
	var cmd: PlayerInput = _cmd()
	assert_eq(cmd.move, Vector2(0, 1), "runs forward hands-free")
	assert_eq(cmd.buttons & PlayerInput.SPRINT, PlayerInput.SPRINT)
	_down(1, p)
	_drag(1, p, p + Vector2(0, r * 0.6))
	await _flush()
	assert_false(_t.sprint_locked, "pulling the stick down releases the lock")
	assert_eq(_cmd().buttons & PlayerInput.SPRINT, 0)


func test_second_flick_while_sprinting_asks_for_tactical_sprint() -> void:
	var p: Vector2 = _stick_start()
	var r: float = _t.stick_radius_px()
	var lock: float = _t.touch_layout.sprint_lock_distance
	_down(0, p)
	_drag(0, p, p + Vector2(0, -r * (lock + 0.1)))
	await _flush()
	assert_true(_t.sprint_locked)
	assert_eq(_cmd().buttons & PlayerInput.TACTICAL_SPRINT, 0, "the first flick only sprints")
	_drag(0, p + Vector2(0, -r * (lock + 0.1)), p + Vector2(0, -r * 0.8))
	await _flush()
	_body.state.sprint = MovementState.Sprint.SPRINT
	_drag(0, p + Vector2(0, -r * 0.8), p + Vector2(0, -r * (lock + 0.2)))
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.TACTICAL_SPRINT, PlayerInput.TACTICAL_SPRINT, "second flick")


func test_look_drag_turns_the_view() -> void:
	var p: Vector2 = _look_start()
	var h: float = _t.safe_rect().size.y
	_down(0, p)
	_drag(0, p, p + Vector2(0.1 * h, -0.05 * h))
	await _flush()
	var cmd: PlayerInput = _cmd()
	var per_height: float = deg_to_rad(_c.tuning.touch_degrees_per_screen_height)
	assert_eq(_c.settings.touch_sens_h, _c.tuning.scale_base, "data default is the base speed")
	assert_near(cmd.yaw, -0.1 * per_height, 1e-4, "dragging right turns right")
	assert_near(cmd.pitch, 0.05 * per_height, 1e-4, "dragging up looks up")
	assert_eq(cmd.move, Vector2.ZERO, "looking does not move")


func test_touch_sensitivity_per_axis() -> void:
	_c.settings.touch_sens_h = 75
	_c.settings.touch_sens_v = 25
	var p: Vector2 = _look_start()
	var h: float = _t.safe_rect().size.y
	_down(0, p)
	_drag(0, p, p + Vector2(0.1 * h, -0.1 * h))
	await _flush()
	var cmd: PlayerInput = _cmd()
	var per_height: float = deg_to_rad(_c.tuning.touch_degrees_per_screen_height)
	assert_near(cmd.yaw, -0.1 * per_height * 2.0, 1e-4, "75: twice as far")
	assert_near(cmd.pitch, 0.1 * per_height * 0.5, 1e-4, "25: half as far")


func test_swipe_acceleration_turns_fast_swipes_further() -> void:
	var now: Array[float] = [10.0]
	_c.clock = func() -> float: return now[0]
	_c.settings.touch_acceleration = 100
	var p: Vector2 = _look_start()
	var h: float = _t.safe_rect().size.y
	var step: Vector2 = Vector2(0.05 * h, 0.0)
	var per_height: float = deg_to_rad(_c.tuning.touch_degrees_per_screen_height)
	_down(0, p)
	await _flush()
	now[0] += 0.5
	_drag(0, p, p + step)  # 0.1 heights per second
	await _flush()
	var slow: float = -_cmd().yaw
	_c.set_view(0.0, 0.0)
	now[0] += 0.05 / _c.tuning.touch_accel_full_speed
	_drag(0, p + step, p + step * 2.0)  # at full speed
	await _flush()
	var fast: float = -_cmd().yaw
	assert_near(slow, 0.05 * per_height, 0.05 * per_height * 0.01, "a slow, precise drag is barely changed")
	assert_near(fast, 0.05 * per_height * (1.0 + _c.tuning.touch_accel_max_boost), 1e-4,
			"a full-speed swipe gets the whole boost")
	_c.settings.touch_acceleration = 0
	_c.set_view(0.0, 0.0)
	now[0] += 0.05 / _c.tuning.touch_accel_full_speed
	_drag(0, p + step * 2.0, p + step * 3.0)
	await _flush()
	assert_near(-_cmd().yaw, 0.05 * per_height, 1e-4, "0 is off")


func test_buttons_hold_and_ads_toggles() -> void:
	var jump: Vector2 = _t.button_center(&"jump")
	_down(0, jump)
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.JUMP, PlayerInput.JUMP)
	_up(0, jump)
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.JUMP, 0)
	var ads: Vector2 = _t.button_center(&"ads")
	_down(0, ads)
	_up(0, ads)
	await _flush()
	assert_true(_t.is_toggled(&"ads"), "a tap turns ADS on")
	assert_eq(_cmd().buttons & PlayerInput.ADS, PlayerInput.ADS)
	assert_eq(_cmd().buttons & PlayerInput.ADS, PlayerInput.ADS, "and it stays on")
	_down(0, ads)
	_up(0, ads)
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.ADS, 0, "a second tap turns it off")


func test_sprint_lock_turns_ads_off() -> void:
	var ads: Vector2 = _t.button_center(&"ads")
	_down(1, ads)
	_up(1, ads)
	var p: Vector2 = _stick_start()
	_down(0, p)
	_drag(0, p, p + Vector2(0, -_t.stick_radius_px() * (_t.touch_layout.sprint_lock_distance + 0.1)))
	await _flush()
	assert_true(_t.sprint_locked)
	assert_false(_t.is_toggled(&"ads"))
	assert_eq(_cmd().buttons & PlayerInput.ADS, 0)


func test_move_look_and_crouch_at_the_same_time() -> void:
	var p: Vector2 = _stick_start()
	var q: Vector2 = _look_start()
	var crouch: Vector2 = _t.button_center(&"crouch")
	_down(0, p)
	_down(1, q)
	_down(2, crouch)
	_drag(0, p, p + Vector2(0, -_t.stick_radius_px()))
	_drag(1, q, q + Vector2(-50, 0))
	await _flush()
	var cmd: PlayerInput = _cmd()
	assert_near(cmd.move.y, 1.0, 1e-4, "moving")
	assert_true(cmd.yaw > 0.0, "looking left")
	assert_eq(cmd.buttons & PlayerInput.CROUCH, PlayerInput.CROUCH, "crouching")


func test_fire_button_fires_and_drags_to_aim() -> void:
	var fire: Vector2 = _t.button_center(&"fire")
	_down(0, fire)
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.FIRE, PlayerInput.FIRE, "holding fire fires")
	_drag(0, fire, fire + Vector2(40, 0))
	await _flush()
	var cmd: PlayerInput = _cmd()
	assert_true(cmd.yaw < 0.0, "dragging the fire button turns the view")
	assert_eq(cmd.buttons & PlayerInput.FIRE, PlayerInput.FIRE, "and keeps firing")
	assert_eq(cmd.buttons & PlayerInput.ADS, 0, "manual mode does not aim")
	_up(0, fire + Vector2(40, 0))
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.FIRE, 0, "lifting stops")


func test_reload_and_swap_buttons() -> void:
	for action: StringName in [&"reload", &"swap"]:
		var at: Vector2 = _t.button_center(action)
		_down(0, at)
		_up(0, at)
		await _flush()
		var bit: int = TouchControls.BUTTON_BITS[action]
		assert_eq(_cmd().buttons & bit, bit, "a tap on %s reaches the next tick" % action)


func test_ads_on_fire_mode() -> void:
	_c.settings.touch_fire_mode = InputSettings.TouchFireMode.ADS_ON_FIRE
	var fire: Vector2 = _t.button_center(&"fire")
	_down(0, fire)
	await _flush()
	assert_eq(_cmd().buttons & (PlayerInput.FIRE | PlayerInput.ADS), PlayerInput.FIRE | PlayerInput.ADS,
			"fire also aims")
	_up(0, fire)
	await _flush()
	assert_eq(_cmd().buttons & (PlayerInput.FIRE | PlayerInput.ADS), 0, "lifting lowers the sights")
	var ads: Vector2 = _t.button_center(&"ads")
	_down(1, ads)
	_up(1, ads)
	_down(0, fire)
	_up(0, fire)
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.ADS, PlayerInput.ADS, "the ADS toggle stays on after firing")


func test_auto_fire_fires_while_a_target_is_under_the_crosshair() -> void:
	var on_target: Array[bool] = [false]
	_t.auto_fire_probe = func() -> bool: return on_target[0]
	_c.settings.touch_fire_mode = InputSettings.TouchFireMode.AUTO
	var q: Vector2 = _look_start()
	_down(0, q)  # touch is the device in use: the HUD shows
	_up(0, q)
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.FIRE, 0)
	on_target[0] = true
	await _flush()
	assert_true(_t.auto_firing)
	assert_eq(_cmd().buttons & PlayerInput.FIRE, PlayerInput.FIRE, "fires on target")
	on_target[0] = false
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.FIRE, 0, "stops off target")
	_c.settings.touch_fire_mode = InputSettings.TouchFireMode.MANUAL
	on_target[0] = true
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.FIRE, 0, "only in auto-fire mode")


func test_left_fire_button_is_optional() -> void:
	var left: Vector2 = _t.button_center(TouchControls.LEFT_FIRE)
	assert_true(_t.active_buttons().has(TouchControls.LEFT_FIRE))
	_down(0, left)
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.FIRE, PlayerInput.FIRE, "the left fire button fires")
	_up(0, left)
	await _flush()
	_c.settings.touch_left_fire = false
	assert_false(_t.active_buttons().has(TouchControls.LEFT_FIRE), "switched off")
	_down(0, left)
	await _flush()
	assert_eq(_cmd().buttons & PlayerInput.FIRE, 0, "and gone")


func test_move_look_fire_and_slide_at_the_same_time() -> void:
	var p: Vector2 = _stick_start()
	var q: Vector2 = _look_start()
	var fire: Vector2 = _t.button_center(&"fire")
	var crouch: Vector2 = _t.button_center(&"crouch")
	_down(0, p)
	_down(1, q)
	_down(2, fire)
	_down(3, crouch)
	_drag(0, p, p + Vector2(0, -_t.stick_radius_px()))
	_drag(1, q, q + Vector2(-50, 0))
	await _flush()
	var cmd: PlayerInput = _cmd()
	assert_near(cmd.move.y, 1.0, 1e-4, "moving")
	assert_true(cmd.yaw > 0.0, "looking left")
	assert_eq(cmd.buttons & (PlayerInput.FIRE | PlayerInput.CROUCH), PlayerInput.FIRE | PlayerInput.CROUCH,
			"firing and crouching")


func test_touches_on_menus_are_ignored() -> void:
	var blocker: Control = Control.new()
	blocker.add_to_group(&"touch_blockers")
	add_child(blocker)
	blocker.position = _t.safe_rect().position
	blocker.size = _t.safe_rect().size * Vector2(0.5, 1.0)
	var p: Vector2 = _stick_start()
	_down(0, p)
	_drag(0, p, p + Vector2(0, -_t.stick_radius_px()))
	await _flush()
	assert_eq(_t.source.move, Vector2.ZERO, "the menu got that touch")
	blocker.free()


func test_using_a_controller_hides_and_releases_the_touch_hud() -> void:
	var tracker: InputDeviceTracker = get_node(^"/root/ActiveInput") as InputDeviceTracker
	var p: Vector2 = _stick_start()
	_down(0, p)
	_drag(0, p, p + Vector2(0, -_t.stick_radius_px() * (_t.touch_layout.sprint_lock_distance + 0.1)))
	await _flush()
	assert_true(_t.visible)
	assert_true(_t.sprint_locked)
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	tracker.note_event(pad)
	assert_false(_t.visible, "hidden while the controller is in use")
	assert_false(_t.sprint_locked)
	assert_eq(_cmd().buttons, 0, "nothing left held")
	_down(1, _look_start())
	await _flush()
	assert_true(_t.visible, "the next touch brings it back")
