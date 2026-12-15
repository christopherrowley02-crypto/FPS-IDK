extends TestCase
## Input data files: settings, the three controller presets and the touch layout.

const LAYOUT_DIR: String = "res://data/input/controller_layouts/"

var _settings: InputSettings
var _touch: TouchLayout


func before_all() -> void:
	_settings = load("res://data/input/input_settings.tres") as InputSettings
	_touch = load("res://data/input/touch_layout.tres") as TouchLayout


func _layout(file: String) -> ControllerLayout:
	return load(LAYOUT_DIR + file) as ControllerLayout


func test_settings_are_sane() -> void:
	assert_not_null(_settings)
	var tuning: LookTuning = load("res://data/input/look_tuning.tres") as LookTuning
	assert_true(tuning.mouse_degrees_per_pixel > 0.0)
	assert_true(tuning.touch_degrees_per_screen_height > 0.0)
	assert_true(tuning.gyro_multiplier > 0.0, "gyro has its own sensitivity")
	assert_true(tuning.stick_degrees_per_second > 0.0)
	assert_eq(tuning.scale_base, 50, "50 is the base speed on every 1-100 scale")
	assert_near(tuning.scale(75), 2.0, 1e-6, "+25 doubles")
	assert_near(tuning.scale(25), 0.5, 1e-6, "-25 halves")
	assert_true(tuning.scale(1) > 0.0 and tuning.scale(100) > tuning.scale(99), "every step counts")
	for sens: int in [_settings.mouse_sens_h, _settings.mouse_sens_v, _settings.touch_sens_h, _settings.touch_sens_v,
			_settings.gyro_sens_h, _settings.gyro_sens_v, _settings.stick_sens_h, _settings.stick_sens_v]:
		assert_between(sens, 1, 100, "sensitivity on the 1-100 scale")
	assert_true(_settings.stick_sens_v < _settings.stick_sens_h, "separate horizontal and vertical speeds")
	for ads: int in [_settings.mouse_ads, _settings.touch_ads, _settings.gyro_ads, _settings.stick_ads,
			_settings.zoom_low, _settings.zoom_high]:
		assert_between(ads, 10, 100, "ADS and zoom percents")
	assert_eq(_settings.touch_acceleration, 0, "acceleration is off until the player turns it on")
	assert_eq(_settings.stick_acceleration, 0)
	assert_between(_settings.stick_accel_ramp_time, 0.1, 1.0)
	assert_true(tuning.high_zoom_from > 1.5, "iron sights use the low zoom setting")
	assert_true(_settings.move_inner_deadzone < _settings.move_outer_deadzone)
	assert_true(_settings.look_inner_deadzone < _settings.look_outer_deadzone)
	assert_between(_settings.trigger_threshold, 0.05, 0.95)
	assert_between(_settings.max_pitch_deg, 60.0, 89.0)
	assert_between(_settings.double_tap_window, 0.15, 0.5)


func test_presets_bind_every_action() -> void:
	for file: String in ["default.tres", "tactical.tres", "bumper_jumper.tres"]:
		var layout: ControllerLayout = _layout(file)
		assert_not_null(layout, file)
		for action: StringName in ControllerLayout.ACTIONS:
			assert_true(layout.is_bound(action), "%s binds %s" % [file, action])
		var used: Array[int] = []
		for action: StringName in layout.buttons:
			assert_false(used.has(layout.buttons[action]), "%s: one action per button" % file)
			used.append(layout.buttons[action])
		assert_eq(layout.triggers.get(&"ads", -1), JOY_AXIS_TRIGGER_LEFT, "%s: ADS on the left trigger" % file)
		assert_eq(layout.buttons.get(&"sprint", -1), JOY_BUTTON_LEFT_STICK, "%s: sprint on L3" % file)


func test_preset_differences() -> void:
	var default_layout: ControllerLayout = _layout("default.tres")
	assert_eq(default_layout.display_name, "Default")
	assert_eq(default_layout.buttons[&"jump"], JOY_BUTTON_A)
	assert_eq(default_layout.buttons[&"crouch"], JOY_BUTTON_B)
	var tactical: ControllerLayout = _layout("tactical.tres")
	assert_eq(tactical.display_name, "Tactical")
	assert_eq(tactical.buttons[&"crouch"], JOY_BUTTON_RIGHT_STICK, "Tactical: crouch/slide on the right stick")
	var bumper: ControllerLayout = _layout("bumper_jumper.tres")
	assert_eq(bumper.display_name, "Bumper Jumper")
	assert_eq(bumper.buttons[&"jump"], JOY_BUTTON_LEFT_SHOULDER, "Bumper Jumper: jump on LB")
	for layout: ControllerLayout in [_layout("default.tres"), tactical, bumper]:
		for action: StringName in ControllerLayout.ACTIONS:
			assert_true(layout.is_bound(action), "%s binds %s" % [layout.display_name, action])
		assert_eq(layout.triggers[&"fire"], JOY_AXIS_TRIGGER_RIGHT, "%s fires on RT" % layout.display_name)
		assert_eq(layout.triggers[&"ads"], JOY_AXIS_TRIGGER_LEFT, "%s aims on LT" % layout.display_name)


func test_touch_layout_fits_and_does_not_overlap() -> void:
	assert_not_null(_touch)
	for action: StringName in [&"jump", &"crouch", &"ads", &"fire", &"fire_left", &"reload", &"swap"]:
		assert_true(_touch.buttons.has(action), "touch button %s" % action)
	var aspect: float = 1280.0 / 720.0
	var actions: Array[StringName] = _touch.buttons.keys()
	for i: int in actions.size():
		var a: Vector3 = _touch.buttons[actions[i]]
		assert_between(a.x, 0.0, 1.0)
		assert_between(a.y, 0.0, 1.0)
		var a_px: Vector2 = Vector2(a.x * aspect, a.y)
		if actions[i] == TouchControls.LEFT_FIRE:
			assert_true(a.x * aspect + a.z <= _touch.look_zone_min_x * aspect, "the left fire button is on the left")
			assert_true(a.y + a.z <= _touch.stick_zone.position.y, "above the stick zone")
		else:
			assert_true(a.x * aspect - a.z >= _touch.look_zone_min_x * aspect, "%s is in the right-hand area" % actions[i])
		for j: int in range(i + 1, actions.size()):
			var b: Vector3 = _touch.buttons[actions[j]]
			var gap: float = a_px.distance_to(Vector2(b.x * aspect, b.y)) - a.z - b.z
			assert_true(gap > 2.0 * _touch.button_hit_slop, "%s and %s don't overlap" % [actions[i], actions[j]])
	assert_true(_touch.sprint_lock_distance > 1.0, "lock marker sits beyond full deflection")


func test_script_defaults_are_neutral() -> void:
	for blank: Resource in [InputSettings.new(), TouchLayout.new(), ControllerLayout.new(), LookTuning.new()]:
		for prop: Dictionary in blank.get_property_list():
			if not (prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var value: Variant = blank.get(prop["name"])
			match typeof(value):
				TYPE_FLOAT, TYPE_INT, TYPE_BOOL:
					assert_eq(float(value), 0.0, "%s defaults to 0/off" % prop["name"])
				TYPE_DICTIONARY:
					assert_true((value as Dictionary).is_empty(), "%s defaults to empty" % prop["name"])
				TYPE_RECT2:
					assert_eq(value, Rect2(), "%s defaults to empty" % prop["name"])
				TYPE_STRING:
					assert_eq(value, "", "%s defaults to empty" % prop["name"])
				_:
					fail("unexpected exported type for %s" % prop["name"])
