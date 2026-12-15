extends TestCase
## The settings menu in the running course, driven by real input events: controller
## rebinding (buttons and triggers, Start cancels), LB/RB tabs, back with cancel, look
## options and sensitivity sliders applied at once, the touch HUD editor (drag, resize, fade, save, cancel,
## reset), layout slots, and the touch HUD hiding while a menu holds input.

const COURSE: String = "res://src/levels/test_course/test_course.tscn"

var _course: TestCourse
var _player: LocalPlayer
var _options: GameMenu
var _menu: SettingsMenu
var _store: UserSettings
var _tracker: InputDeviceTracker


func before_each() -> void:
	_store = get_node(^"/root/Settings") as UserSettings
	_tracker = get_node(^"/root/ActiveInput") as InputDeviceTracker
	_course = (load(COURSE) as PackedScene).instantiate() as TestCourse
	add_child(_course)
	_player = _course.player
	_player.body.auto_simulate = false
	_options = _course.options
	_menu = _options.settings_menu
	await wait_frames(1)


func after_each() -> void:
	_course.free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_note_key()


func _note_key() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	_tracker.note_event(key)


func _open_settings() -> void:
	_options.open()
	_options.button(&"settings").pressed.emit()


func _pad_button(button: int, pressed: bool = true) -> void:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.device = 0
	e.button_index = button
	e.pressed = pressed
	Input.parse_input_event(e)


func _pad_axis(axis: int, value: float) -> void:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)


func _cancel() -> void:
	var e: InputEventAction = InputEventAction.new()
	e.action = &"ui_cancel"
	e.pressed = true
	Input.parse_input_event(e)


func _window(canvas_pos: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * canvas_pos


func _mouse_drag(from: Vector2, to: Vector2) -> void:
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.position = _window(from)
	down.global_position = down.position
	Input.parse_input_event(down)
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = _window(to)
	move.global_position = move.position
	move.relative = get_viewport().get_final_transform().basis_xform(to - from)
	move.screen_relative = move.relative
	Input.parse_input_event(move)
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = move.position
	up.global_position = move.position
	Input.parse_input_event(up)


func test_opens_on_the_controller_tab_with_focus() -> void:
	_open_settings()
	assert_true(_menu.visible)
	assert_eq(_menu.tabs.current_tab, 0)
	assert_true(_menu.controller_tab.preset_button().has_focus(), "focus starts on the first row")
	assert_true(_menu.controller_tab.preset_button().text.contains("Default"))


func test_press_to_bind_with_a_real_pad_and_play_with_it() -> void:
	_open_settings()
	_menu.controller_tab.row(&"jump").pressed.emit()
	assert_true(_menu.controller_tab.status_text().contains("Start cancels"))
	_pad_button(JOY_BUTTON_RIGHT_STICK)
	_pad_button(JOY_BUTTON_RIGHT_STICK, false)
	await wait_frames(2)
	assert_eq(_store.controller_layout.buttons[&"jump"], JOY_BUTTON_RIGHT_STICK)
	assert_eq(_menu.controller_tab.listening, &"")
	assert_true(_menu.controller_tab.preset_button().text.contains(UserSettings.CUSTOM_NAME))
	assert_eq(_menu.controller_tab.status_text(), ControllerSettingsTab.HINT, "R3 was free: no swap")
	_options.close()
	_pad_button(JOY_BUTTON_RIGHT_STICK)
	await wait_frames(2)
	var cmd: PlayerInput = _player.input.build_command(1)
	assert_true(cmd.has(PlayerInput.JUMP), "R3 jumps now")
	_pad_button(JOY_BUTTON_RIGHT_STICK, false)
	await wait_frames(2)


func test_triggers_can_be_bound_and_start_cancels() -> void:
	_open_settings()
	_menu.controller_tab.row(&"crouch").pressed.emit()
	_pad_button(JOY_BUTTON_START)
	await wait_frames(2)
	assert_eq(_menu.controller_tab.listening, &"", "Start cancelled")
	assert_true(_menu.visible, "and did not close the menu")
	assert_eq(_store.controller_layout.buttons[&"crouch"], JOY_BUTTON_B, "binding unchanged")
	_menu.controller_tab.row(&"crouch").pressed.emit()
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait_frames(2)
	assert_eq(_store.controller_layout.triggers[&"crouch"], JOY_AXIS_TRIGGER_RIGHT)
	_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait_frames(2)


func test_shoulders_switch_tabs_and_cancel_goes_back() -> void:
	_open_settings()
	_pad_button(JOY_BUTTON_RIGHT_SHOULDER)
	await wait_frames(2)
	assert_eq(_menu.tabs.current_tab, 1, "RB: next tab")
	assert_true(_menu.touch_tab.button(&"fire_mode").has_focus(), "focus moves into the tab")
	_pad_button(JOY_BUTTON_LEFT_SHOULDER)
	await wait_frames(2)
	assert_eq(_menu.tabs.current_tab, 0, "LB: previous tab")
	_cancel()
	await wait_frames(2)
	assert_false(_menu.visible, "cancel leaves settings")
	assert_true(_options.is_open(), "back on the course menu")
	assert_true(_options.button(&"settings").has_focus())


func test_look_options_apply_to_the_player_at_once() -> void:
	_open_settings()
	_menu.show_tab(2)
	_menu.look_tab.button(&"invert").pressed.emit()
	assert_true(_player.input.settings.invert_y, "the player's input uses the saved settings")
	assert_true(_menu.look_tab.button(&"invert").text.ends_with("On"))
	_menu.look_tab.button(&"vibration").pressed.emit()
	assert_false(_player.rumble.settings.vibration_enabled, "rumble follows the toggle")


func test_dpad_right_on_a_sensitivity_slider_saves_and_applies() -> void:
	_open_settings()
	_menu.show_tab(2)
	var row: SettingsSlider = _menu.look_tab.slider(&"stick_h")
	var before: int = _store.input.stick_sens_h
	row.slider.grab_focus()
	_pad_button(JOY_BUTTON_DPAD_RIGHT)
	_pad_button(JOY_BUTTON_DPAD_RIGHT, false)
	await wait_frames(2)
	assert_eq(_store.input.stick_sens_h, before + 1, "one step up")
	assert_eq(_player.input.settings.stick_sens_h, before + 1, "the player's input uses it at once")
	assert_eq(row.value_text(), "%d" % (before + 1))
	_pad_button(JOY_BUTTON_DPAD_DOWN)
	_pad_button(JOY_BUTTON_DPAD_DOWN, false)
	await wait_frames(2)
	assert_true(_menu.look_tab.slider(&"stick_v").slider.has_focus(), "d-pad down moves to the next row")


func test_look_sliders_show_saved_values_and_order_sections_by_platform() -> void:
	_store.input.touch_acceleration = 0
	_store.input.look_inner_deadzone = 0.12
	_open_settings()
	_menu.show_tab(2)
	_menu.look_tab.refresh()
	assert_eq(_menu.look_tab.slider(&"touch_accel").value_text(), "Off", "0 acceleration reads Off")
	assert_eq(_menu.look_tab.slider(&"look_inner").value_text(), "12%")
	var titles: PackedStringArray = _menu.look_tab.section_titles()
	var first: String = "Touch" if InputDeviceTracker.is_touch_platform() else "Mouse"
	assert_eq(titles[0], first, "the device this platform uses comes first")
	assert_eq(Array(titles.slice(-2)), ["Zoom (percent of ADS sensitivity)", "General"])
	_menu.look_tab.slider(&"look_inner").slider.value = 0.2
	assert_near(_player.input.settings.look_inner_deadzone, 0.2, 1e-6, "dragging a slider applies it")


func test_every_tab_gets_the_same_panel_filling_the_safe_area() -> void:
	_open_settings()
	var panel: Control = _menu.tabs.get_parent().get_parent() as Control
	var area: Rect2 = SafeArea.rect(_menu)
	var first: Rect2 = panel.get_global_rect()
	assert_true(area.encloses(first), "inside the safe area")
	assert_near(first.size.y, area.size.y - 2.0 * SettingsMenu.SCREEN_MARGIN, 1.0, "as tall as it allows")
	_menu.show_tab(2)
	await wait_frames(1)
	assert_eq(panel.get_global_rect(), first, "switching tabs keeps the panel")
	var look: Rect2 = _menu.look_tab.get_global_rect()
	assert_true(look.end.y > first.end.y - 3.0 * SettingsRows.ROW_HEIGHT,
			"the Look list reaches down to the Back row")


func test_editor_drag_moves_a_button_and_save_updates_the_hud() -> void:
	_open_settings()
	_menu.touch_tab.button(&"edit").pressed.emit()
	var editor: TouchLayoutEditor = _menu.editor
	assert_true(editor.visible)
	var from: Vector2 = editor.preview.button_center(&"jump")
	var to: Vector2 = from + Vector2(-200, -100)
	_mouse_drag(from, to)
	await wait_frames(2)
	assert_eq(editor.selected, &"jump")
	assert_true(editor.preview.button_center(&"jump").distance_to(to) < 2.0,
			"dragged to %s, at %s" % [to, editor.preview.button_center(&"jump")])
	assert_eq(_player.touch.button_center(&"jump"), from, "the HUD is unchanged until Save")
	editor.toolbar_button(&"save").pressed.emit()
	assert_false(editor.visible)
	assert_true(_player.touch.button_center(&"jump").distance_to(to) < 2.0, "HUD uses the saved layout")


func test_editor_resizes_fades_resets_and_cancels() -> void:
	_open_settings()
	_menu.touch_tab.button(&"edit").pressed.emit()
	var editor: TouchLayoutEditor = _menu.editor
	editor.select(&"ads")
	editor.size_slider().value = 1.0
	assert_near(editor.working.buttons[&"ads"].z, TouchLayoutEditor.BUTTON_RADIUS_RANGE.y, 0.0001)
	editor.select(TouchLayoutEditor.STICK)
	editor.size_slider().value = 0.0
	assert_near(editor.working.stick_radius, TouchLayoutEditor.STICK_RADIUS_RANGE.x, 0.0001)
	editor.opacity_slider().value = 0.3
	assert_near(editor.working.opacity, 0.3, 0.0001)
	editor.toolbar_button(&"cancel").pressed.emit()
	assert_eq(_store.touch_layout().buttons, UserSettings.DEFAULT_TOUCH.buttons, "cancel keeps the slot")
	_menu.touch_tab.button(&"edit").pressed.emit()
	editor.select(&"ads")
	editor.move_selected(Vector2(5000, 5000))
	var ads: Vector3 = editor.working.buttons[&"ads"]
	assert_true(ads.x < 1.0 and ads.y < 1.0, "kept on screen: %s" % ads)
	editor.toolbar_button(&"reset").pressed.emit()
	assert_eq(editor.working.buttons, UserSettings.DEFAULT_TOUCH.buttons, "reset to default")


func test_layout_slots_switch_the_hud() -> void:
	var edited: TouchLayout = TouchLayout.new()
	UserSettings.copy_resource(UserSettings.DEFAULT_TOUCH, edited)
	edited.buttons[&"jump"] = Vector3(0.1, 0.1, 0.08)
	_store.store_touch_layout(1, edited)
	_open_settings()
	_menu.touch_tab.button(&"slot").pressed.emit()
	assert_eq(_store.touch_slot, 1)
	assert_true(_menu.touch_tab.button(&"slot").text.contains("2 of 3"))
	assert_eq(_player.touch.touch_layout, _store.touch_layouts[1])
	_menu.touch_tab.button(&"reset").pressed.emit()
	assert_eq(_store.touch_layouts[1].buttons, UserSettings.DEFAULT_TOUCH.buttons)


func test_touch_hud_hides_while_a_menu_is_open() -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	_tracker.note_event(touch)
	assert_true(_player.touch.visible)
	_options.open()
	assert_false(_player.touch.visible, "hidden behind the menu")
	_options.close()
	assert_true(_player.touch.visible)


func test_every_touch_button_has_an_icon() -> void:
	for action: StringName in UserSettings.DEFAULT_TOUCH.buttons:
		assert_not_null(_player.touch.icons.get(action, null), "%s icon" % action)
	assert_not_null(_player.touch.icons.get(TouchControls.SPRINT_LOCK_ICON, null), "sprint lock icon")
