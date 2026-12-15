extends TestCase
## Saved settings: every change is written to disk and read back; damaged or partial
## files fall back to defaults; controller rebinding swaps on conflict and never
## leaves an action unbound; Start cannot be bound.

const TEMP_PATH: String = "user://test_settings_roundtrip.cfg"

var _store: UserSettings


func before_each() -> void:
	_store = UserSettings.new()
	_store.storage_path = TEMP_PATH
	_delete_temp()


func after_each() -> void:
	_store.free()
	_delete_temp()


func _delete_temp() -> void:
	if FileAccess.file_exists(TEMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))


func _reloaded() -> UserSettings:
	var other: UserSettings = UserSettings.new()
	other.storage_path = TEMP_PATH
	other.load_saved()
	return other


func test_defaults_come_from_the_data_resources() -> void:
	assert_eq(_store.input.stick_sens_h, UserSettings.DEFAULT_INPUT.stick_sens_h)
	assert_eq(_store.controller_layout_name(), "Default")
	assert_eq(_store.touch_layout().buttons, UserSettings.DEFAULT_TOUCH.buttons)
	assert_eq(_store.touch_layouts.size(), 3, "three saved HUD layouts")
	_store.input.invert_y = true
	assert_false(UserSettings.DEFAULT_INPUT.invert_y, "the shipped data is never edited")


func test_everything_round_trips_through_the_file() -> void:
	_store.input.invert_y = true
	_store.input.gyro_mode = InputSettings.GyroMode.ALWAYS
	_store.commit_input()
	_store.bind_controller(&"jump", JOY_BUTTON_RIGHT_SHOULDER, false)
	var edited: TouchLayout = TouchLayout.new()
	UserSettings.copy_resource(_store.touch_layouts[2], edited)
	edited.buttons[&"jump"] = Vector3(0.5, 0.2, 0.1)
	edited.opacity = 0.4
	edited.stick_radius = 0.15
	_store.store_touch_layout(2, edited)
	_store.set_touch_slot(2)
	var other: UserSettings = _reloaded()
	assert_true(other.input.invert_y)
	assert_eq(other.input.gyro_mode, InputSettings.GyroMode.ALWAYS)
	assert_eq(other.controller_layout.buttons[&"jump"], JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq(other.controller_layout_name(), UserSettings.CUSTOM_NAME)
	assert_eq(other.touch_slot, 2)
	assert_eq(other.touch_layout().buttons[&"jump"], Vector3(0.5, 0.2, 0.1))
	assert_near(other.touch_layout().opacity, 0.4, 0.0001)
	assert_near(other.touch_layout().stick_radius, 0.15, 0.0001)
	assert_eq(other.touch_layouts[0].buttons, UserSettings.DEFAULT_TOUCH.buttons, "other slots untouched")
	other.free()


func test_damaged_or_partial_files_fall_back_to_defaults() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("input", "invert_y", "yes please")
	cfg.set_value("input", "stick_sens_h", 77)
	cfg.set_value("input", "stick_sens_v", 500)
	cfg.set_value("input", "touch_acceleration", -3)
	cfg.set_value("input", "stick_yaw_speed_deg", 321.0)
	cfg.set_value("controller", "buttons", {&"jump": 4})
	cfg.set_value("controller", "triggers", {})
	cfg.set_value("touch_0", "buttons", {&"jump": Vector3(0.3, 0.3, 0.09), &"retired_button": Vector3.ONE})
	cfg.save(TEMP_PATH)
	var other: UserSettings = _reloaded()
	assert_false(other.input.invert_y, "a value of the wrong type is ignored")
	assert_eq(other.input.stick_sens_h, 77, "good values still load")
	assert_eq(other.input.stick_sens_v, 100, "a scale past 100 is clamped")
	assert_eq(other.input.touch_acceleration, 0, "and below its range too")
	assert_eq(other.controller_layout_name(), "Default", "incomplete bindings keep the preset")
	assert_eq(other.touch_layouts[0].buttons[&"jump"], Vector3(0.3, 0.3, 0.09))
	assert_eq(other.touch_layouts[0].buttons[&"ads"], UserSettings.DEFAULT_TOUCH.buttons[&"ads"],
			"a button missing from the file keeps its default place")
	assert_false(other.touch_layouts[0].buttons.has(&"retired_button"))
	other.free()


func test_bindings_saved_before_weapons_existed_still_load() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("controller", "buttons", {&"jump": JOY_BUTTON_RIGHT_STICK, &"crouch": JOY_BUTTON_B,
			&"sprint": JOY_BUTTON_LEFT_STICK})
	cfg.set_value("controller", "triggers", {&"ads": JOY_AXIS_TRIGGER_LEFT})
	cfg.save(TEMP_PATH)
	var other: UserSettings = _reloaded()
	assert_eq(other.controller_layout.buttons[&"jump"], JOY_BUTTON_RIGHT_STICK, "the player's binding is kept")
	assert_eq(other.controller_layout.triggers[&"fire"], JOY_AXIS_TRIGGER_RIGHT, "new actions get their defaults")
	assert_eq(other.controller_layout.buttons[&"reload"], JOY_BUTTON_X)
	assert_eq(other.controller_layout.buttons[&"swap"], JOY_BUTTON_Y)
	other.free()
	# A new action whose default input the player already used: the file is not trusted.
	cfg.set_value("controller", "buttons", {&"jump": JOY_BUTTON_X, &"crouch": JOY_BUTTON_B,
			&"sprint": JOY_BUTTON_LEFT_STICK})
	cfg.save(TEMP_PATH)
	other = _reloaded()
	assert_eq(other.controller_layout_name(), "Default")
	other.free()


func test_binding_a_used_input_swaps_the_two_actions() -> void:
	var layout: ControllerLayout = _store.controller_layout
	var crouch_button: int = layout.buttons[&"crouch"]
	var jump_button: int = layout.buttons[&"jump"]
	var swapped: StringName = _store.bind_controller(&"jump", crouch_button, false)
	assert_eq(swapped, &"crouch")
	assert_eq(layout.buttons[&"jump"], crouch_button)
	assert_eq(layout.buttons[&"crouch"], jump_button, "crouch took jump's old button")
	assert_eq(_store.controller_layout_name(), UserSettings.CUSTOM_NAME)
	_store.bind_controller(&"jump", jump_button, false)
	assert_eq(_store.controller_layout_name(), "Default", "matching a preset again shows its name")


func test_buttons_and_triggers_swap_across_kinds() -> void:
	var layout: ControllerLayout = _store.controller_layout
	_store.bind_controller(&"jump", JOY_AXIS_TRIGGER_LEFT, true)
	assert_eq(layout.triggers[&"jump"], JOY_AXIS_TRIGGER_LEFT)
	assert_false(layout.buttons.has(&"jump"))
	assert_eq(layout.buttons[&"ads"], JOY_BUTTON_A, "ADS moved from the trigger to jump's old button")
	for action: StringName in ControllerLayout.ACTIONS:
		assert_true(layout.is_bound(action), "%s still bound" % action)


func test_start_and_unknown_actions_cannot_be_bound() -> void:
	expect_errors(2)
	_store.bind_controller(&"jump", JOY_BUTTON_START, false)
	_store.bind_controller(&"fly", JOY_BUTTON_X, false)
	assert_eq(_store.controller_layout_name(), "Default", "nothing changed")


func test_presets_apply_and_name_themselves() -> void:
	_store.apply_controller_preset(1)
	assert_eq(_store.controller_layout_name(), "Tactical")
	assert_eq(_store.controller_layout.buttons[&"crouch"], JOY_BUTTON_RIGHT_STICK)
	assert_eq(_store.controller_layout.display_name, "Tactical")
	_store.apply_controller_preset(2)
	assert_eq(_store.controller_layout.buttons[&"jump"], JOY_BUTTON_LEFT_SHOULDER, "Bumper Jumper")
