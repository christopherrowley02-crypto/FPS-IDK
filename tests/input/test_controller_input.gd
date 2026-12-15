extends TestCase
## Controller source: sticks through Input (as a real pad reports them), presets,
## trigger threshold, sprint click and tactical sprint, unplugging.

const PAD: int = 0

var _settings: InputSettings
var _pad: ControllerInput


func before_all() -> void:
	_settings = load("res://data/input/input_settings.tres") as InputSettings


func before_each() -> void:
	_pad = ControllerInput.new()
	_pad.layout = load("res://data/input/controller_layouts/default.tres") as ControllerLayout


func after_each() -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		_axis_event(axis, 0.0)
	await wait_frames(2)


func _axis_event(axis: JoyAxis, value: float) -> void:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.device = PAD
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)


## Sets stick axes the way a pad does, then waits for Input to take them. Parsed
## events are buffered until the next main-loop iteration flushes them; a test
## resumed from a physics tick needs two process frames to be sure of a flush.
func _sticks(left: Vector2, right: Vector2) -> void:
	_axis_event(JOY_AXIS_LEFT_X, left.x)
	_axis_event(JOY_AXIS_LEFT_Y, left.y)
	_axis_event(JOY_AXIS_RIGHT_X, right.x)
	_axis_event(JOY_AXIS_RIGHT_Y, right.y)
	await wait_frames(2)
	_pad.device = PAD


func _button(button: JoyButton, pressed: bool, sprinting: bool = false) -> void:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.device = PAD
	e.button_index = button
	e.pressed = pressed
	assert_true(_pad.handle_event(e, _settings, sprinting))


func _trigger(axis: JoyAxis, value: float) -> void:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.device = PAD
	e.axis = axis
	e.axis_value = value
	assert_true(_pad.handle_event(e, _settings, false))


func test_left_stick_moves_with_deadzones() -> void:
	await _sticks(Vector2(0.0, -0.5), Vector2.ZERO)
	_pad.poll(1.0 / 60.0, _settings, 1.0)
	var span: float = _settings.move_outer_deadzone - _settings.move_inner_deadzone
	assert_near(_pad.move.y, (0.5 - _settings.move_inner_deadzone) / span, 1e-4, "stick up is forward")
	assert_near(_pad.move.x, 0.0, 1e-6)
	await _sticks(Vector2(0.05, -0.05), Vector2.ZERO)
	_pad.poll(1.0 / 60.0, _settings, 1.0)
	assert_eq(_pad.move, Vector2.ZERO, "drift inside the deadzone is ignored")
	await _sticks(Vector2(1.0, 0.0), Vector2.ZERO)
	_pad.poll(1.0 / 60.0, _settings, 1.0)
	assert_near(_pad.move.x, 1.0, 1e-6, "full right")


func test_right_stick_turns_at_separate_horizontal_and_vertical_speeds() -> void:
	await _sticks(Vector2.ZERO, Vector2(1.0, 0.0))
	_pad.poll(0.5, _settings, 1.0)
	assert_near(_pad.look.x, -deg_to_rad(_settings.stick_yaw_speed_deg) * 0.5, 1e-5, "full right for 0.5 s")
	_pad.look = Vector2.ZERO
	await _sticks(Vector2.ZERO, Vector2(0.0, -1.0))
	_pad.poll(0.5, _settings, 1.0)
	assert_near(_pad.look.y, deg_to_rad(_settings.stick_pitch_speed_deg) * 0.5, 1e-5, "full up for 0.5 s")
	_pad.look = Vector2.ZERO
	_pad.poll(0.5, _settings, _settings.controller_ads_multiplier)
	assert_near(_pad.look.y, deg_to_rad(_settings.stick_pitch_speed_deg) * 0.5 * _settings.controller_ads_multiplier,
			1e-5, "ADS sensitivity")


func test_response_curve_changes_partial_deflection() -> void:
	await _sticks(Vector2.ZERO, Vector2(0.5, 0.0))
	var speeds: Array[float] = []
	for curve: InputSettings.ResponseCurve in [InputSettings.ResponseCurve.LINEAR,
			InputSettings.ResponseCurve.STANDARD, InputSettings.ResponseCurve.DYNAMIC]:
		var s: InputSettings = _settings.duplicate() as InputSettings
		s.look_curve = curve
		_pad.look = Vector2.ZERO
		_pad.poll(1.0, s, 1.0)
		speeds.append(-_pad.look.x)
	var deflection: float = (0.5 - _settings.look_inner_deadzone) / (_settings.look_outer_deadzone - _settings.look_inner_deadzone)
	var full: float = deg_to_rad(_settings.stick_yaw_speed_deg)
	assert_near(speeds[0], full * deflection, 1e-5, "linear")
	assert_near(speeds[1], full * deflection * deflection, 1e-5, "standard")
	assert_near(speeds[2], full * deflection * deflection * (3.0 - 2.0 * deflection), 1e-5, "dynamic")


func test_default_preset_buttons() -> void:
	_button(JOY_BUTTON_A, true)
	assert_eq(_pad.held & PlayerInput.JUMP, PlayerInput.JUMP, "A jumps")
	_button(JOY_BUTTON_A, false)
	assert_eq(_pad.held & PlayerInput.JUMP, 0)
	_button(JOY_BUTTON_B, true)
	assert_eq(_pad.held & PlayerInput.CROUCH, PlayerInput.CROUCH, "B crouches")
	assert_eq(_pad.device, PAD, "the pad that pressed is the active pad")


func test_tactical_and_bumper_jumper_presets() -> void:
	_pad.layout = load("res://data/input/controller_layouts/tactical.tres") as ControllerLayout
	_button(JOY_BUTTON_B, true)
	assert_eq(_pad.held, 0, "Tactical: B does nothing yet")
	_button(JOY_BUTTON_RIGHT_STICK, true)
	assert_eq(_pad.held & PlayerInput.CROUCH, PlayerInput.CROUCH, "Tactical: R3 crouches")
	_pad.reset()
	_pad.layout = load("res://data/input/controller_layouts/bumper_jumper.tres") as ControllerLayout
	_button(JOY_BUTTON_A, true)
	assert_eq(_pad.held, 0, "Bumper Jumper: A does nothing yet")
	_button(JOY_BUTTON_LEFT_SHOULDER, true)
	assert_eq(_pad.held & PlayerInput.JUMP, PlayerInput.JUMP, "Bumper Jumper: LB jumps")


func test_trigger_threshold() -> void:
	var t: float = _settings.trigger_threshold
	_trigger(JOY_AXIS_TRIGGER_LEFT, t - 0.05)
	assert_eq(_pad.held & PlayerInput.ADS, 0, "light squeeze below the threshold")
	_trigger(JOY_AXIS_TRIGGER_LEFT, t + 0.05)
	assert_eq(_pad.held & PlayerInput.ADS, PlayerInput.ADS, "past the threshold aims")
	_trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	assert_eq(_pad.held & PlayerInput.ADS, PlayerInput.ADS)
	_trigger(JOY_AXIS_TRIGGER_LEFT, t - 0.05)
	assert_eq(_pad.held & PlayerInput.ADS, 0, "released")


func test_sprint_click_holds_until_the_stick_is_released() -> void:
	await _sticks(Vector2(0.0, -1.0), Vector2.ZERO)
	_button(JOY_BUTTON_LEFT_STICK, true)
	assert_true(_pad.sprint_engaged)
	assert_true(_pad.sprint_restart, "asks for a fresh sprint press")
	_button(JOY_BUTTON_LEFT_STICK, false)
	_pad.poll(1.0 / 60.0, _settings, 1.0)
	assert_eq(_pad.held & PlayerInput.SPRINT, PlayerInput.SPRINT, "stays engaged after the click")
	await _sticks(Vector2.ZERO, Vector2.ZERO)
	_pad.poll(1.0 / 60.0, _settings, 1.0)
	assert_false(_pad.sprint_engaged, "stick released")
	assert_eq(_pad.held & PlayerInput.SPRINT, 0)
	await _sticks(Vector2(0.0, -1.0), Vector2.ZERO)
	_button(JOY_BUTTON_LEFT_STICK, true)
	await _sticks(Vector2(0.0, 0.6), Vector2.ZERO)
	_pad.poll(1.0 / 60.0, _settings, 1.0)
	assert_false(_pad.sprint_engaged, "pulling back stops sprint")


func test_click_while_sprinting_asks_for_tactical_sprint() -> void:
	_button(JOY_BUTTON_LEFT_STICK, true, true)
	assert_eq(_pad.latched & PlayerInput.TACTICAL_SPRINT, PlayerInput.TACTICAL_SPRINT)
	assert_false(_pad.sprint_restart, "no sprint restart for a tactical request")


func test_unplugging_releases_everything() -> void:
	await _sticks(Vector2(0.0, -1.0), Vector2.ZERO)
	_button(JOY_BUTTON_LEFT_STICK, true)
	_trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_pad.disconnect_device()
	assert_eq(_pad.device, -1)
	assert_eq(_pad.held, 0, "nothing stays held")
	_pad.poll(1.0 / 60.0, _settings, 1.0)
	assert_eq(_pad.move, Vector2.ZERO)
