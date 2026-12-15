class_name LookSettingsTab
extends ScrollContainer
## Look settings for every device, on 1–100 scales (50 is the base speed, +25 doubles
## it): horizontal, vertical and ADS sensitivity per device, swipe and stick
## acceleration, zoom multipliers, deadzones, trigger threshold, response curve, gyro,
## invert Y and vibration. The section for the device in use on this platform comes
## first. Every change is saved at once. Scrolls to follow controller focus.

const CURVES: PackedStringArray = ["Linear", "Standard", "Dynamic"]
const GYRO: PackedStringArray = ["Off", "ADS only", "Always"]
const TUNING: LookTuning = preload("res://data/input/look_tuning.tres")

var store: UserSettings
var _box: VBoxContainer
var _buttons: Dictionary[StringName, Button] = {}
var _sliders: Dictionary[StringName, SettingsSlider] = {}
## Slider id -> InputSettings property it edits.
var _props: Dictionary[StringName, StringName] = {}


func _init(settings_store: UserSettings) -> void:
	store = settings_store
	name = "Look"
	follow_focus = true
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override(&"separation", 6)
	add_child(_box)
	var sections: Array[Callable] = [_touch_section, _gyro_section, _controller_section, _mouse_section]
	if not InputDeviceTracker.is_touch_platform():
		sections = [_mouse_section, _controller_section, _touch_section, _gyro_section]
	for section: Callable in sections:
		section.call()
	_header("Zoom (percent of ADS sensitivity)")
	_percent(&"zoom_low", "Iron sights (below %sx)" % _zoom_text(), &"zoom_low")
	_percent(&"zoom_high", "Scopes (%sx and up)" % _zoom_text(), &"zoom_high")
	_header("General")
	_button(&"invert")
	refresh()


func button(id: StringName) -> Button:
	return _buttons[id]


func slider(id: StringName) -> SettingsSlider:
	return _sliders[id]


## Section titles in the order shown.
func section_titles() -> PackedStringArray:
	var titles: PackedStringArray = []
	for child: Node in _box.get_children():
		if child is Label:
			titles.append((child as Label).text)
	return titles


func refresh() -> void:
	var s: InputSettings = store.input
	_buttons[&"curve"].text = "Stick response curve: %s" % CURVES[s.look_curve]
	_buttons[&"gyro"].text = "Gyro aiming: %s" % GYRO[s.gyro_mode]
	_buttons[&"invert"].text = "Invert look Y: %s" % ("On" if s.invert_y else "Off")
	_buttons[&"vibration"].text = "Controller vibration: %s" % ("On" if s.vibration_enabled else "Off")
	for id: StringName in _sliders:
		_sliders[id].set_value_quiet(float(s.get(_props[id])))


func _touch_section() -> void:
	_header("Touch")
	_scale(&"touch_h", "Horizontal", &"touch_sens_h")
	_scale(&"touch_v", "Vertical", &"touch_sens_v")
	_percent(&"touch_ads", "ADS (percent of hip)", &"touch_ads")
	_amount(&"touch_accel", "Swipe acceleration", &"touch_acceleration")


func _gyro_section() -> void:
	_header("Gyro")
	_button(&"gyro")
	_scale(&"gyro_h", "Horizontal", &"gyro_sens_h")
	_scale(&"gyro_v", "Vertical", &"gyro_sens_v")
	_percent(&"gyro_ads", "ADS (percent of hip)", &"gyro_ads")


func _controller_section() -> void:
	_header("Controller")
	_scale(&"stick_h", "Horizontal", &"stick_sens_h")
	_scale(&"stick_v", "Vertical", &"stick_sens_v")
	_percent(&"stick_ads", "ADS (percent of hip)", &"stick_ads")
	_amount(&"stick_accel", "Look acceleration", &"stick_acceleration")
	_row(&"stick_ramp", "Acceleration ramp", &"stick_accel_ramp_time", 0.1, 1.0, 0.05,
			func(v: float) -> String: return "%.2f s" % v)
	_button(&"curve")
	_fraction(&"look_inner", "Look deadzone, inner", &"look_inner_deadzone", 0.0, 0.3)
	_fraction(&"look_outer", "Look deadzone, outer", &"look_outer_deadzone", 0.7, 1.0)
	_fraction(&"move_inner", "Move deadzone, inner", &"move_inner_deadzone", 0.0, 0.3)
	_fraction(&"move_outer", "Move deadzone, outer", &"move_outer_deadzone", 0.7, 1.0)
	_fraction(&"trigger", "Trigger threshold", &"trigger_threshold", 0.05, 0.9)
	_button(&"vibration")


func _mouse_section() -> void:
	_header("Mouse")
	_scale(&"mouse_h", "Horizontal", &"mouse_sens_h")
	_scale(&"mouse_v", "Vertical", &"mouse_sens_v")
	_percent(&"mouse_ads", "ADS (percent of hip)", &"mouse_ads")


func _header(text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_color_override(&"font_color", Color(0.62, 0.78, 1.0))
	_box.add_child(l)


func _button(id: StringName) -> void:
	_buttons[id] = SettingsRows.button(_box, _on_pressed.bind(id))


## A 1–100 sensitivity scale.
func _scale(id: StringName, title: String, prop: StringName) -> void:
	_row(id, title, prop, 1.0, 100.0, 1.0, func(v: float) -> String: return "%d" % roundi(v))


func _percent(id: StringName, title: String, prop: StringName) -> void:
	_row(id, title, prop, 1.0, 100.0, 1.0, func(v: float) -> String: return "%d%%" % roundi(v))


## 0 (off) to 100.
func _amount(id: StringName, title: String, prop: StringName) -> void:
	_row(id, title, prop, 0.0, 100.0, 1.0,
			func(v: float) -> String: return "Off" if roundi(v) == 0 else "%d" % roundi(v))


## A 0–1 setting shown as a percent of stick or trigger travel.
func _fraction(id: StringName, title: String, prop: StringName, low: float, high: float) -> void:
	_row(id, title, prop, low, high, 0.01, func(v: float) -> String: return "%d%%" % roundi(v * 100.0))


func _row(id: StringName, title: String, prop: StringName, low: float, high: float, step: float,
		format: Callable) -> void:
	_props[id] = prop
	_sliders[id] = SettingsSlider.create(_box, title, low, high, step, format, _on_slid.bind(prop))


func _on_slid(value: float, prop: StringName) -> void:
	var s: InputSettings = store.input
	if typeof(s.get(prop)) == TYPE_INT:
		s.set(prop, roundi(value))
	else:
		s.set(prop, value)
	store.commit_input()


func _on_pressed(id: StringName) -> void:
	var s: InputSettings = store.input
	match id:
		&"curve":
			s.look_curve = ((s.look_curve + 1) % CURVES.size()) as InputSettings.ResponseCurve
		&"gyro":
			s.gyro_mode = ((s.gyro_mode + 1) % GYRO.size()) as InputSettings.GyroMode
		&"invert":
			s.invert_y = not s.invert_y
		&"vibration":
			s.vibration_enabled = not s.vibration_enabled
	store.commit_input()
	refresh()


static func _zoom_text() -> String:
	return String.num(TUNING.high_zoom_from, 1).trim_suffix(".0")
