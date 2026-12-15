class_name LookSettingsTab
extends VBoxContainer
## Look and feel options that apply to every device: response curve, gyro aiming,
## invert Y and controller vibration.

const CURVES: PackedStringArray = ["Linear", "Standard", "Dynamic"]
const GYRO: PackedStringArray = ["Off", "ADS only", "Always"]

var store: UserSettings
var _buttons: Dictionary[StringName, Button] = {}


func _init(settings_store: UserSettings) -> void:
	store = settings_store
	name = "Look"
	add_theme_constant_override(&"separation", 6)
	for id: StringName in [&"curve", &"gyro", &"invert", &"vibration"]:
		_buttons[id] = SettingsRows.button(self, _on_pressed.bind(id))
	refresh()


func button(id: StringName) -> Button:
	return _buttons[id]


func refresh() -> void:
	var s: InputSettings = store.input
	_buttons[&"curve"].text = "Stick response curve: %s" % CURVES[s.look_curve]
	_buttons[&"gyro"].text = "Gyro aiming: %s" % GYRO[s.gyro_mode]
	_buttons[&"invert"].text = "Invert look Y: %s" % ("On" if s.invert_y else "Off")
	_buttons[&"vibration"].text = "Controller vibration: %s" % ("On" if s.vibration_enabled else "Off")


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
