class_name ControllerSettingsTab
extends VBoxContainer
## Controller bindings: start from a preset, then press an action and the button or
## trigger you want for it. If another action already uses that input, the two swap,
## so every action stays bound. Start is reserved for menus and cancels a binding.

const ACTION_NAMES: Dictionary[StringName, String] = {
	&"fire": "Fire",
	&"ads": "Aim down sights",
	&"jump": "Jump · mantle",
	&"crouch": "Crouch · slide",
	&"sprint": "Sprint · tactical sprint",
	&"reload": "Reload",
	&"swap": "Swap weapon",
}
## Trigger travel that counts as choosing a trigger while binding.
const TRIGGER_PICK: float = 0.6
const HINT: String = "Choose an action, then press the button or trigger you want for it."

var store: UserSettings
## Action waiting for an input, or &"".
var listening: StringName = &""
var _preset: Button
var _rows: Dictionary[StringName, Button] = {}
var _glyphs: Dictionary[StringName, ButtonGlyph] = {}
var _status: Label
var _tracker: InputDeviceTracker


func _init(settings_store: UserSettings) -> void:
	store = settings_store
	name = "Controller"
	add_theme_constant_override(&"separation", 6)
	_preset = SettingsRows.button(self, _next_preset)
	for action: StringName in ControllerLayout.ACTIONS:
		var row: HBoxContainer = HBoxContainer.new()
		add_child(row)
		_rows[action] = SettingsRows.button(row, _listen.bind(action))
		var glyph: ButtonGlyph = ButtonGlyph.new()
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(glyph)
		_glyphs[action] = glyph
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(560, 48)  # a width, or autowrap collapses the column
	add_child(_status)
	store.controller_layout_changed.connect(refresh)


func _ready() -> void:
	_tracker = get_node_or_null(^"/root/ActiveInput") as InputDeviceTracker
	if _tracker != null:
		_tracker.glyph_family_changed.connect(func(_f: InputDeviceTracker.GlyphFamily) -> void: refresh())
	refresh()


func row(action: StringName) -> Button:
	return _rows[action]


func preset_button() -> Button:
	return _preset


func status_text() -> String:
	return _status.text


func refresh() -> void:
	var family: InputDeviceTracker.GlyphFamily = _tracker.glyph_family if _tracker != null \
			else InputDeviceTracker.GlyphFamily.XBOX
	var layout: ControllerLayout = store.controller_layout
	_preset.text = "Preset: %s" % store.controller_layout_name()
	for action: StringName in _rows:
		var waiting: bool = listening == action
		_rows[action].text = ("%s: press a button…" if waiting else "%s") % ACTION_NAMES.get(action, String(action))
		var button: int = int(layout.buttons.get(action, -1))
		var axis: int = int(layout.triggers.get(action, -1))
		_glyphs[action].show_prompt(button, axis, family)
	if listening == &"":
		_status.text = HINT


func _next_preset() -> void:
	cancel_listen()
	store.apply_controller_preset((store.controller_preset_index() + 1) % UserSettings.PRESETS.size())


func _listen(action: StringName) -> void:
	listening = action
	_status.text = "Press a button or trigger for %s. Start cancels." % ACTION_NAMES.get(action, String(action))
	refresh()


func cancel_listen() -> void:
	if listening == &"":
		return
	var action: StringName = listening
	listening = &""
	refresh()
	_rows[action].grab_focus()


## While listening, takes the next input. Returns true if the event was used (the
## menu must not act on it).
func handle_capture(event: InputEvent) -> bool:
	if listening == &"":
		return false
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button != null:
		if button.pressed:
			if button.button_index == JOY_BUTTON_START:
				cancel_listen()
			elif UserSettings.is_bindable_button(button.button_index):
				_bind(button.button_index, false)
		return true
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion != null:
		if UserSettings.is_bindable_trigger(motion.axis) and motion.axis_value >= TRIGGER_PICK:
			_bind(motion.axis, true)
		return true  # sticks must not move menu focus while binding
	if event.is_action_pressed(&"ui_cancel") or (event is InputEventMouseButton and event.is_pressed()) \
			or (event is InputEventScreenTouch and event.is_pressed()):
		cancel_listen()
		return true
	return false


func _bind(index: int, is_trigger: bool) -> void:
	var action: StringName = listening
	listening = &""
	var swapped: StringName = store.bind_controller(action, index, is_trigger)
	refresh()
	if swapped != &"":
		_status.text = "%s took that input; %s got the old one." % [ACTION_NAMES.get(action, String(action)),
				ACTION_NAMES.get(swapped, String(swapped))]
	_rows[action].grab_focus()
