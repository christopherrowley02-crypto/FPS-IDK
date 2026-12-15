class_name CourseOptions
extends Control
## Test-course menu: ADS weapon class, controller preset, look curve, gyro mode,
## invert Y and back to start. Opens with Tab, the controller's Start button or the
## ≡ touch button. Every option is a button, so a controller navigates it with the
## d-pad and A/Cross (focus is visible) and touch taps it. Changes last for this run;
## saved settings arrive with the settings menus in Milestone 8.

signal reset_requested

const CURVES: PackedStringArray = ["Linear", "Standard", "Dynamic"]
const GYRO: PackedStringArray = ["Off", "ADS only", "Always"]
const OPTIONS: Array[StringName] = [&"class", &"preset", &"curve", &"gyro", &"invert", &"reset", &"close"]

var player: LocalPlayer
var _panel: PanelContainer
var _menu_button: Button
var _buttons: Dictionary[StringName, Button] = {}
var _class_index: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_button = Button.new()
	_menu_button.text = "≡"
	_menu_button.custom_minimum_size = Vector2(64, 64)
	_menu_button.add_theme_font_size_override(&"font_size", 32)
	_menu_button.focus_mode = Control.FOCUS_NONE
	_menu_button.add_to_group(&"touch_blockers")
	_menu_button.pressed.connect(toggle)
	add_child(_menu_button)
	# Top right: the debug overlay owns the top left, the touch stick the lower left.
	_menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_panel = PanelContainer.new()
	_panel.add_to_group(&"touch_blockers")
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.12)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	_panel.add_theme_stylebox_override(&"panel", style)
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(460, 0)
	_panel.add_child(box)
	var title: Label = Label.new()
	title.text = "Course options"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for id: StringName in OPTIONS:
		var b: Button = Button.new()
		b.custom_minimum_size = Vector2(0, 52)
		b.disabled = true
		b.pressed.connect(_on_pressed.bind(id))
		box.add_child(b)
		_buttons[id] = b
	_panel.hide()
	_refresh()


func is_open() -> bool:
	return _panel.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	_panel.show()
	_refresh()
	_panel.reset_size()
	_panel.position = (size - _panel.size) * 0.5
	if player != null:
		player.touch.release_all()
		player.input.set_suspended(true)
	_buttons[&"class"].grab_focus()


func close() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_panel.hide()
	if player != null:
		player.input.set_suspended(false)


func button(id: StringName) -> Button:
	return _buttons[id]


func _unhandled_input(event: InputEvent) -> void:
	var start: InputEventJoypadButton = event as InputEventJoypadButton
	var key: InputEventKey = event as InputEventKey
	if (start != null and start.pressed and start.button_index == JOY_BUTTON_START) \
			or (key != null and key.pressed and not key.echo and key.physical_keycode == KEY_TAB):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _sorted_classes() -> Array[StringName]:
	var classes: Array[StringName] = player.body.config.ads_speed_by_weapon_class.keys()
	classes.sort()
	return classes


func _on_pressed(id: StringName) -> void:
	if player == null:
		return
	var settings: InputSettings = player.input.settings
	match id:
		&"class":
			var classes: Array[StringName] = _sorted_classes()
			_class_index = (_class_index + 1) % classes.size()
			player.body.equip_weapon_class(classes[_class_index])
		&"preset":
			player.input.set_layout((player.input.layout_index + 1) % player.input.layouts.size())
			player.controls_help.refresh()
		&"curve":
			settings.look_curve = ((settings.look_curve + 1) % CURVES.size()) as InputSettings.ResponseCurve
		&"gyro":
			settings.gyro_mode = ((settings.gyro_mode + 1) % GYRO.size()) as InputSettings.GyroMode
		&"invert":
			settings.invert_y = not settings.invert_y
		&"reset":
			reset_requested.emit()
			close()
		&"close":
			close()
	_refresh()


func _refresh() -> void:
	if _buttons.is_empty() or player == null:
		return
	var settings: InputSettings = player.input.settings
	var classes: Array[StringName] = _sorted_classes()
	var current: StringName = classes[_class_index]
	_buttons[&"class"].text = "ADS weapon class: %s (%.1f m/s)" % [String(current).to_upper(),
			player.body.config.ads_speed(current)]
	_buttons[&"preset"].text = "Controller preset: %s" % player.input.layout().display_name
	_buttons[&"curve"].text = "Look curve: %s" % CURVES[settings.look_curve]
	_buttons[&"gyro"].text = "Gyro aiming: %s" % GYRO[settings.gyro_mode]
	_buttons[&"invert"].text = "Invert look Y: %s" % ("On" if settings.invert_y else "Off")
	_buttons[&"reset"].text = "Back to start"
	_buttons[&"close"].text = "Close"


## Called by the level once the player exists.
func set_player(p: LocalPlayer) -> void:
	player = p
	_class_index = maxi(0, _sorted_classes().find(p.body.state.weapon_class))
	for b: Button in _buttons.values():
		b.disabled = false
	_refresh()
