extends TestCase
## ActiveInput: the device in use switches on the next event from another device;
## glyph family from the pad's name or vendor; unplugging falls back.

var _tracker: InputDeviceTracker
var _kinds: Array[InputDeviceTracker.Kind] = []


func before_each() -> void:
	_tracker = InputDeviceTracker.new()
	add_child(_tracker)
	_kinds.clear()
	_tracker.device_changed.connect(func(kind: InputDeviceTracker.Kind) -> void: _kinds.append(kind))


func after_each() -> void:
	_tracker.free()


func test_switches_on_events_from_each_device() -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	_tracker.note_event(touch)
	assert_eq(_tracker.kind, InputDeviceTracker.Kind.TOUCH)
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.device = 3
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	_tracker.note_event(button)
	assert_eq(_tracker.kind, InputDeviceTracker.Kind.CONTROLLER)
	assert_eq(_tracker.joypad, 3)
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	_tracker.note_event(key)
	assert_eq(_tracker.kind, InputDeviceTracker.Kind.KEYBOARD_MOUSE)
	assert_eq(_kinds, [InputDeviceTracker.Kind.TOUCH, InputDeviceTracker.Kind.CONTROLLER,
			InputDeviceTracker.Kind.KEYBOARD_MOUSE] as Array[InputDeviceTracker.Kind])


func test_stick_drift_and_emulated_mouse_do_not_switch() -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	_tracker.note_event(touch)
	var drift: InputEventJoypadMotion = InputEventJoypadMotion.new()
	drift.axis = JOY_AXIS_LEFT_X
	drift.axis_value = 0.1
	_tracker.note_event(drift)
	var emulated: InputEventMouseButton = InputEventMouseButton.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	emulated.pressed = true
	_tracker.note_event(emulated)
	assert_eq(_tracker.kind, InputDeviceTracker.Kind.TOUCH, "still touch")
	drift.axis_value = 0.8
	_tracker.note_event(drift)
	assert_eq(_tracker.kind, InputDeviceTracker.Kind.CONTROLLER, "a real push switches")


func test_glyph_family_from_name_and_vendor() -> void:
	var xbox: InputDeviceTracker.GlyphFamily = InputDeviceTracker.GlyphFamily.XBOX
	var ps: InputDeviceTracker.GlyphFamily = InputDeviceTracker.GlyphFamily.PLAYSTATION
	var generic: InputDeviceTracker.GlyphFamily = InputDeviceTracker.GlyphFamily.GENERIC
	assert_eq(InputDeviceTracker.family_for("PS5 Controller", {}), ps)
	assert_eq(InputDeviceTracker.family_for("DualSense Wireless Controller", {}), ps)
	assert_eq(InputDeviceTracker.family_for("PS4 Controller", {}), ps)
	assert_eq(InputDeviceTracker.family_for("Xbox Series Controller", {}), xbox)
	assert_eq(InputDeviceTracker.family_for("XInput Controller", {}), xbox)
	assert_eq(InputDeviceTracker.family_for("8BitDo Pro 2", {}), generic)
	assert_eq(InputDeviceTracker.family_for("Wireless Controller", {"vendor_id": 0x054C}), ps, "Sony vendor id")
	assert_eq(InputDeviceTracker.family_for("Controller", {"vendor_id": 0x045E}), xbox, "Microsoft vendor id")


func test_unplugging_the_active_pad_falls_back() -> void:
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.device = 7
	button.pressed = true
	_tracker.note_event(button)
	var gone: Array[int] = []
	_tracker.joypad_disconnected.connect(func(device: int) -> void: gone.append(device))
	_tracker._on_joy_connection_changed(7, false)
	assert_eq(gone, [7] as Array[int])
	assert_eq(_tracker.joypad, -1)
	var expected: InputDeviceTracker.Kind = InputDeviceTracker.Kind.TOUCH if InputDeviceTracker.is_touch_platform() \
			else InputDeviceTracker.Kind.KEYBOARD_MOUSE
	assert_eq(_tracker.kind, expected, "back to the platform's own input")
