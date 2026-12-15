extends TestCase
## LocalInputCollector: merging devices into one command per tick, tap latching,
## sprint re-engage edges, look clamping, presets, unplugging, and driving a real
## PlayerBody from keyboard events end to end.

const COLLECTOR_SCENE: PackedScene = preload("res://src/input/local_input_collector.tscn")

var _c: LocalInputCollector
var _tick: int = 0


func before_each() -> void:
	_c = COLLECTOR_SCENE.instantiate() as LocalInputCollector
	add_child(_c)
	_tick = 0


func after_each() -> void:
	_c.free()


func _cmd() -> PlayerInput:
	_tick += 1
	return _c.build_command(_tick)


func _key(code: Key, pressed: bool) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.device = InputEvent.DEVICE_ID_KEYBOARD
	e.physical_keycode = code
	e.pressed = pressed
	return e


func test_tap_between_ticks_reaches_exactly_one_command() -> void:
	_c.handle_event(_key(KEY_SPACE, true))
	_c.handle_event(_key(KEY_SPACE, false))
	assert_eq(_cmd().buttons & PlayerInput.JUMP, PlayerInput.JUMP, "the tap is in the next command")
	assert_eq(_cmd().buttons & PlayerInput.JUMP, 0, "and only that one")


func test_held_buttons_stay_set_until_released() -> void:
	_c.handle_event(_key(KEY_C, true))
	for i: int in 5:
		assert_eq(_cmd().buttons & PlayerInput.CROUCH, PlayerInput.CROUCH)
	_c.handle_event(_key(KEY_C, false))
	assert_eq(_cmd().buttons & PlayerInput.CROUCH, 0)


func test_sprint_reengage_sends_one_released_tick() -> void:
	_c.controller.press(PlayerInput.SPRINT)
	assert_eq(_cmd().buttons & PlayerInput.SPRINT, PlayerInput.SPRINT)
	_c.controller.sprint_restart = true
	assert_eq(_cmd().buttons & PlayerInput.SPRINT, 0, "one tick released")
	assert_eq(_cmd().buttons & PlayerInput.SPRINT, PlayerInput.SPRINT, "then pressed again")
	_c.controller.release(PlayerInput.SPRINT)
	_cmd()
	_c.controller.sprint_restart = true
	_c.controller.press(PlayerInput.SPRINT)
	assert_eq(_cmd().buttons & PlayerInput.SPRINT, PlayerInput.SPRINT, "no gap needed when it was released")


func test_move_comes_from_the_strongest_device() -> void:
	_c.handle_event(_key(KEY_D, true))
	_c.controller.move = Vector2(0.0, 0.4)
	assert_eq(_cmd().move, Vector2(1, 0), "keyboard is stronger")
	_c.handle_event(_key(KEY_D, false))
	assert_eq(_cmd().move, Vector2(0.0, 0.4), "devices do not add up")


func test_look_applies_and_pitch_is_clamped() -> void:
	_c.set_view(0.5, 0.0)
	_c.keyboard_mouse.look = Vector2(0.25, 10.0)
	var cmd: PlayerInput = _cmd()
	assert_near(cmd.yaw, 0.75, 1e-6)
	assert_near(cmd.pitch, deg_to_rad(_c.settings.max_pitch_deg), 1e-6, "clamped looking up")
	_c.gyro.look = Vector2(0.0, -100.0)
	assert_near(_cmd().pitch, -deg_to_rad(_c.settings.max_pitch_deg), 1e-6, "clamped looking down")


func test_aiming_scales_mouse_look() -> void:
	_c.keyboard_mouse.mouse_captured = true
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.device = InputEvent.DEVICE_ID_MOUSE
	motion.screen_relative = Vector2(-100, 0)
	_c.handle_event(motion)
	var hip: float = _c.yaw
	var rmb: InputEventMouseButton = InputEventMouseButton.new()
	rmb.device = InputEvent.DEVICE_ID_MOUSE
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	_c.handle_event(rmb)
	_c.set_mouse_captured(true)
	_c.set_view(0.0, 0.0)
	var again: InputEventMouseMotion = InputEventMouseMotion.new()
	again.device = InputEvent.DEVICE_ID_MOUSE
	again.screen_relative = Vector2(-100, 0)
	_c.handle_event(again)
	assert_near(_c.yaw, hip * _c.settings.mouse_ads / 100.0 * _c.settings.zoom_low / 100.0, 1e-6)
	_c.set_mouse_captured(false)


func test_aiming_uses_the_zoom_setting_for_the_optic_in_hand() -> void:
	var soldier: PlayerBody = (load("res://src/sim/player/soldier.tscn") as PackedScene).instantiate() as PlayerBody
	soldier.auto_simulate = false
	add_child(soldier)
	_c.body = soldier
	assert_eq(_c.ads_scale(80), 1.0, "from the hip every device uses its full sensitivity")
	_c.keyboard_mouse.press(PlayerInput.ADS)
	soldier.combat.equip_now([CombatWorld.MK4])
	assert_true(CombatWorld.MK4.ads_zoom < _c.tuning.high_zoom_from)
	assert_near(_c.ads_scale(80), 0.8 * _c.settings.zoom_low / 100.0, 1e-6, "iron sights: the low-zoom setting")
	soldier.combat.equip_now([CombatWorld.R700])
	assert_true(CombatWorld.R700.ads_zoom >= _c.tuning.high_zoom_from)
	assert_near(_c.ads_scale(80), 0.8 * _c.settings.zoom_high / 100.0, 1e-6, "the R700 scope: the high-zoom setting")
	_c.keyboard_mouse.release(PlayerInput.ADS)
	_c.body = null
	soldier.free()


func test_controller_presets_switch() -> void:
	assert_eq(_c.layout().display_name, "Default")
	_c.set_layout(1)
	assert_eq(_c.layout().display_name, "Tactical")
	var r3: InputEventJoypadButton = InputEventJoypadButton.new()
	r3.button_index = JOY_BUTTON_RIGHT_STICK
	r3.pressed = true
	_c.handle_event(r3)
	assert_eq(_cmd().buttons & PlayerInput.CROUCH, PlayerInput.CROUCH, "R3 crouches on Tactical")
	_c.set_layout(2)
	assert_eq(_c.layout().display_name, "Bumper Jumper")
	assert_eq(_c.controller.held, 0, "switching preset releases held buttons")


func test_unplugging_the_pad_resets_the_controller() -> void:
	var tracker: InputDeviceTracker = get_node(^"/root/ActiveInput") as InputDeviceTracker
	var lt: InputEventJoypadMotion = InputEventJoypadMotion.new()
	lt.device = 5
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	lt.axis_value = 1.0
	_c.handle_event(lt)
	assert_eq(_c.controller.device, 5)
	assert_true(_c.is_ads())
	tracker.joypad_disconnected.emit(5)
	assert_eq(_c.controller.device, -1)
	assert_false(_c.is_ads(), "no stuck ADS after unplugging")


func test_drives_a_player_body_from_keyboard_events() -> void:
	var world: MovementWorld = MovementWorld.new()
	add_child(world)
	var body: PlayerBody = world.spawn()
	_c.body = body
	_c.set_view(PI * 0.5, 0.0)
	body.input_provider = _c.provider
	body.auto_simulate = true
	await wait_physics_ticks(5)
	var start: Vector3 = body.global_position
	Input.parse_input_event(_key(KEY_W, true))
	await wait_physics_ticks(40)
	assert_near(body.horizontal_speed(), 4.8, 1e-3, "walking")
	assert_true(body.global_position.x < start.x - 2.0, "yaw 90° walks towards -X")
	assert_near(body.global_position.z, start.z, 1e-3)
	Input.parse_input_event(_key(KEY_W, false))
	await wait_physics_ticks(10)
	assert_near(body.horizontal_speed(), 0.0, 1e-4, "stopped")
	world.free()
