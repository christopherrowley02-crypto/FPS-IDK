class_name ControllerInput
extends InputSource
## A gamepad through a ControllerLayout preset. The left stick moves, the right stick
## looks (deadzones, response curve, separate horizontal / vertical / ADS speeds),
## triggers count as pressed past trigger_threshold (ADS and fire). Sprint is a click: it stays
## engaged until the stick is released or pulled back, and a click while already
## sprinting asks for a tactical sprint.

const BUTTON_BITS: Dictionary[StringName, int] = {
	&"jump": PlayerInput.JUMP,
	&"crouch": PlayerInput.CROUCH,
	&"ads": PlayerInput.ADS,
	&"fire": PlayerInput.FIRE,
	&"reload": PlayerInput.RELOAD,
	&"swap": PlayerInput.SWAP,
}

var layout: ControllerLayout
## Joypad device id in use, or -1.
var device: int = -1
var sprint_engaged: bool = false
var _trigger_down: Dictionary[int, bool] = {}


## Handles one joypad event. `is_sprinting` tells whether the controlled body is
## sprinting right now. Returns true if the event belonged to this device.
func handle_event(event: InputEvent, settings: InputSettings, is_sprinting: bool) -> bool:
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button != null:
		device = button.device
		_set_action(layout.action_for_button(button.button_index), button.pressed, is_sprinting)
		return true
	var axis: InputEventJoypadMotion = event as InputEventJoypadMotion
	if axis != null:
		device = axis.device if absf(axis.axis_value) > settings.look_inner_deadzone else device
		var action: StringName = layout.action_for_trigger(axis.axis)
		if action != &"":
			var down: bool = axis.axis_value >= settings.trigger_threshold
			if down != _trigger_down.get(axis.axis, false):
				_trigger_down[axis.axis] = down
				_set_action(action, down, is_sprinting)
		return true
	return false


## Reads the sticks of the active pad. Call once per frame.
func poll(delta: float, settings: InputSettings, look_scale: float) -> void:
	if device < 0:
		move = Vector2.ZERO
		return
	var raw_move: Vector2 = Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X),
			-Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	move = StickMath.apply_deadzone(raw_move, settings.move_inner_deadzone, settings.move_outer_deadzone)
	var raw_look: Vector2 = Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
	var shaped: Vector2 = StickMath.apply_curve(
			StickMath.apply_deadzone(raw_look, settings.look_inner_deadzone, settings.look_outer_deadzone),
			settings.look_curve)
	var invert: float = -1.0 if settings.invert_y else 1.0
	look += Vector2(-shaped.x * deg_to_rad(settings.stick_yaw_speed_deg),
			-shaped.y * deg_to_rad(settings.stick_pitch_speed_deg) * invert) * delta * look_scale
	if sprint_engaged and (move.length() <= 0.0 or move.y < 0.0):
		sprint_engaged = false
		release(PlayerInput.SPRINT)


func _set_action(action: StringName, down: bool, is_sprinting: bool) -> void:
	if action == &"sprint":
		if not down:
			return
		if is_sprinting:
			request(PlayerInput.TACTICAL_SPRINT)
		else:
			sprint_engaged = true
			sprint_restart = true
			press(PlayerInput.SPRINT)
	elif BUTTON_BITS.has(action):
		if down:
			press(BUTTON_BITS[action])
		else:
			release(BUTTON_BITS[action])


## Forgets the pad (unplugged): nothing stays held.
func disconnect_device() -> void:
	device = -1
	reset()


## Nothing held, sprint not engaged, triggers read afresh (layout changes, menus).
func reset() -> void:
	super.reset()
	sprint_engaged = false
	_trigger_down.clear()
