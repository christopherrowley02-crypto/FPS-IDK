class_name KeyboardMouseInput
extends InputSource
## Keyboard and mouse, through the InputMap actions move_*, jump, crouch, sprint, ads,
## fire, reload and swap. Shift is hold-to-sprint; a second press within
## double_tap_window asks for a tactical sprint. Mouse look and mouse buttons work only
## while the mouse is captured (the click that captures it does not fire). Mouse
## events that Godot emulates from touches are ignored.

const MOVE_ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right"]
const BUTTON_BITS: Dictionary[StringName, int] = {
	&"jump": PlayerInput.JUMP,
	&"crouch": PlayerInput.CROUCH,
	&"sprint": PlayerInput.SPRINT,
	&"ads": PlayerInput.ADS,
	&"fire": PlayerInput.FIRE,
	&"reload": PlayerInput.RELOAD,
	&"swap": PlayerInput.SWAP,
}

var mouse_captured: bool = false
var _move_keys: Dictionary[StringName, bool] = {}
## Bits held by mouse buttons, let go when the mouse is released.
var _mouse_bits: int = 0
var _last_sprint_press: float = -1000.0


## Handles one event. Mouse look uses the horizontal and vertical sensitivities on
## `tuning`'s scale, times `look_scale` (ADS); `now` is in seconds. Mouse look has no
## acceleration: one centimetre of mouse is always the same turn. Returns true if the
## event belonged to this device.
func handle_event(event: InputEvent, settings: InputSettings, tuning: LookTuning, look_scale: float,
		now: float) -> bool:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		if motion.device == InputEvent.DEVICE_ID_EMULATION or not mouse_captured:
			return false
		var rad_per_px: Vector2 = tuning.scales(settings.mouse_sens_h, settings.mouse_sens_v) \
				* deg_to_rad(tuning.mouse_degrees_per_pixel) * look_scale
		var invert: float = -1.0 if settings.invert_y else 1.0
		look += Vector2(-motion.screen_relative.x * rad_per_px.x, -motion.screen_relative.y * invert * rad_per_px.y)
		return true
	if event is InputEventMouseButton and (event.device == InputEvent.DEVICE_ID_EMULATION or not mouse_captured):
		return false
	if not (event is InputEventKey or event is InputEventMouseButton):
		return false
	if event.is_echo():
		return true
	for action: StringName in MOVE_ACTIONS:
		if event.is_action(action):
			_move_keys[action] = event.is_pressed()
			_update_move()
			return true
	for action: StringName in BUTTON_BITS:
		if event.is_action(action):
			var bit: int = BUTTON_BITS[action]
			if event.is_pressed():
				if bit == PlayerInput.SPRINT:
					if now - _last_sprint_press <= settings.double_tap_window:
						request(PlayerInput.TACTICAL_SPRINT)
					_last_sprint_press = now
				press(bit)
				if event is InputEventMouseButton:
					_mouse_bits |= bit
			else:
				release(bit)
				_mouse_bits &= ~bit
			return true
	return false


func _update_move() -> void:
	var x: float = _key_axis(&"move_right") - _key_axis(&"move_left")
	var y: float = _key_axis(&"move_forward") - _key_axis(&"move_back")
	move = Vector2(x, y).limit_length(1.0)


func _key_axis(action: StringName) -> float:
	return 1.0 if _move_keys.get(action, false) else 0.0


## Lets go of everything mouse buttons hold (the mouse was released mid-press).
func release_mouse_buttons() -> void:
	release(_mouse_bits)
	_mouse_bits = 0


func reset() -> void:
	super.reset()
	_move_keys.clear()
	_mouse_bits = 0
