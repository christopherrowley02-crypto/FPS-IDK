extends TestCase
## Keyboard and mouse source: WASD, buttons, double-tap tactical sprint, mouse look.

var _settings: InputSettings
var _tuning: LookTuning
var _kbm: KeyboardMouseInput


func before_all() -> void:
	_settings = load("res://data/input/input_settings.tres") as InputSettings
	_tuning = load("res://data/input/look_tuning.tres") as LookTuning


func before_each() -> void:
	_kbm = KeyboardMouseInput.new()


func _key(code: Key, pressed: bool, now: float = 0.0) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.device = InputEvent.DEVICE_ID_KEYBOARD
	e.physical_keycode = code
	e.pressed = pressed
	assert_true(_kbm.handle_event(e, _settings, _tuning, 1.0, now), "key %s handled" % OS.get_keycode_string(code))


func _motion(rel: Vector2, device: int = InputEvent.DEVICE_ID_MOUSE, scale: float = 1.0,
		settings: InputSettings = null) -> bool:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.device = device
	e.relative = rel
	e.screen_relative = rel
	return _kbm.handle_event(e, settings if settings != null else _settings, _tuning, scale, 0.0)


func test_wasd_moves_with_normalised_diagonals() -> void:
	_key(KEY_W, true)
	assert_eq(_kbm.move, Vector2(0, 1))
	_key(KEY_D, true)
	assert_near(_kbm.move.length(), 1.0, 1e-6, "diagonal is not faster")
	assert_near(_kbm.move.angle(), Vector2(1, 1).angle(), 1e-6)
	_key(KEY_W, false)
	assert_eq(_kbm.move, Vector2(1, 0))
	_key(KEY_D, false)
	_key(KEY_S, true)
	assert_eq(_kbm.move, Vector2(0, -1))
	_key(KEY_A, true)
	_key(KEY_D, true)
	assert_eq(_kbm.move, Vector2(0, -1), "opposite keys cancel")


func test_buttons_hold_and_latch() -> void:
	_key(KEY_SPACE, true)
	assert_eq(_kbm.held & PlayerInput.JUMP, PlayerInput.JUMP)
	_key(KEY_SPACE, false)
	assert_eq(_kbm.held & PlayerInput.JUMP, 0, "released")
	assert_eq(_kbm.latched & PlayerInput.JUMP, PlayerInput.JUMP, "the tap is remembered for the next tick")
	_key(KEY_C, true)
	assert_eq(_kbm.held & PlayerInput.CROUCH, PlayerInput.CROUCH, "C crouches")
	_key(KEY_C, false)
	_key(KEY_CTRL, true)
	assert_eq(_kbm.held & PlayerInput.CROUCH, PlayerInput.CROUCH, "Ctrl crouches")
	var rmb: InputEventMouseButton = InputEventMouseButton.new()
	rmb.device = InputEvent.DEVICE_ID_MOUSE
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	assert_false(_kbm.handle_event(rmb, _settings, _tuning, 1.0, 0.0), "mouse buttons do nothing until the mouse is captured")
	assert_eq(_kbm.held & PlayerInput.ADS, 0)
	_kbm.mouse_captured = true
	assert_true(_kbm.handle_event(rmb, _settings, _tuning, 1.0, 0.0))
	assert_eq(_kbm.held & PlayerInput.ADS, PlayerInput.ADS, "right mouse button aims")
	var lmb: InputEventMouseButton = InputEventMouseButton.new()
	lmb.device = InputEvent.DEVICE_ID_MOUSE
	lmb.button_index = MOUSE_BUTTON_LEFT
	lmb.pressed = true
	assert_true(_kbm.handle_event(lmb, _settings, _tuning, 1.0, 0.0))
	assert_eq(_kbm.held & PlayerInput.FIRE, PlayerInput.FIRE, "left mouse button fires")
	_kbm.release_mouse_buttons()
	assert_eq(_kbm.held & (PlayerInput.FIRE | PlayerInput.ADS), 0, "releasing the mouse lets go of its buttons")
	_key(KEY_R, true)
	assert_eq(_kbm.latched & PlayerInput.RELOAD, PlayerInput.RELOAD, "R reloads")
	_key(KEY_R, false)
	_key(KEY_Q, true)
	assert_eq(_kbm.latched & PlayerInput.SWAP, PlayerInput.SWAP, "Q swaps")
	_key(KEY_Q, false)


func test_shift_double_tap_requests_tactical_sprint() -> void:
	_key(KEY_SHIFT, true, 10.0)
	assert_eq(_kbm.held & PlayerInput.SPRINT, PlayerInput.SPRINT, "hold to sprint")
	assert_eq(_kbm.latched & PlayerInput.TACTICAL_SPRINT, 0)
	_key(KEY_SHIFT, false, 10.1)
	_key(KEY_SHIFT, true, 10.1 + _settings.double_tap_window - 0.11)
	assert_eq(_kbm.latched & PlayerInput.TACTICAL_SPRINT, PlayerInput.TACTICAL_SPRINT, "second tap in time")
	_kbm.latched = 0
	_key(KEY_SHIFT, false, 20.0)
	_key(KEY_SHIFT, true, 20.0 + _settings.double_tap_window + 0.5)
	assert_eq(_kbm.latched & PlayerInput.TACTICAL_SPRINT, 0, "too slow for a double tap")


func test_mouse_look_only_while_captured() -> void:
	assert_false(_motion(Vector2(100, 0)), "ignored while the mouse is free")
	assert_eq(_kbm.look, Vector2.ZERO)
	_kbm.mouse_captured = true
	assert_true(_motion(Vector2(100, -50)))
	var per_px: float = deg_to_rad(_tuning.mouse_degrees_per_pixel)
	assert_eq(_settings.mouse_sens_h, _tuning.scale_base, "data default is the base speed")
	assert_near(_kbm.look.x, -100.0 * per_px, 1e-6, "moving right turns right (yaw down)")
	assert_near(_kbm.look.y, 50.0 * per_px, 1e-6, "moving up looks up")
	_kbm.look = Vector2.ZERO
	_motion(Vector2(100, 0), InputEvent.DEVICE_ID_MOUSE, 0.5)
	assert_near(_kbm.look.x, -50.0 * per_px, 1e-6, "ADS scale applies")
	var fast: InputSettings = _settings.duplicate() as InputSettings
	fast.mouse_sens_h = 100
	fast.mouse_sens_v = 1
	_kbm.look = Vector2.ZERO
	_motion(Vector2(100, -100), InputEvent.DEVICE_ID_MOUSE, 1.0, fast)
	assert_near(_kbm.look.x, -100.0 * per_px * 4.0, 1e-6, "100: four times the base")
	assert_near(_kbm.look.y, 100.0 * per_px * pow(2.0, -49.0 / 25.0), 1e-6, "1: about a quarter")


func test_mouse_events_emulated_from_touch_are_ignored() -> void:
	_kbm.mouse_captured = true
	assert_false(_motion(Vector2(100, 0), InputEvent.DEVICE_ID_EMULATION))
	assert_eq(_kbm.look, Vector2.ZERO)
	var tap: InputEventMouseButton = InputEventMouseButton.new()
	tap.device = InputEvent.DEVICE_ID_EMULATION
	tap.button_index = MOUSE_BUTTON_RIGHT
	tap.pressed = true
	assert_false(_kbm.handle_event(tap, _settings, _tuning, 1.0, 0.0))
	assert_eq(_kbm.held, 0)


func test_invert_y() -> void:
	var inverted: InputSettings = _settings.duplicate() as InputSettings
	inverted.invert_y = true
	_kbm.mouse_captured = true
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.device = InputEvent.DEVICE_ID_MOUSE
	e.screen_relative = Vector2(0, -10)
	_kbm.handle_event(e, inverted, _tuning, 1.0, 0.0)
	assert_true(_kbm.look.y < 0.0, "moving up looks down when inverted")
