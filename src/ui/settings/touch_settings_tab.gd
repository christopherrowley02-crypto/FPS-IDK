class_name TouchSettingsTab
extends VBoxContainer
## Touch controls: fire mode, the optional left fire button, and HUD layouts (pick
## one of the saved slots, edit it, or put it back to default).

signal edit_requested

var store: UserSettings
var _buttons: Dictionary[StringName, Button] = {}


func _init(settings_store: UserSettings) -> void:
	store = settings_store
	name = "Touch"
	add_theme_constant_override(&"separation", 6)
	for id: StringName in [&"fire_mode", &"left_fire", &"slot", &"edit", &"reset"]:
		_buttons[id] = SettingsRows.button(self, _on_pressed.bind(id))
	var hint: Label = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(560, 0)  # a width, or autowrap collapses the column
	hint.text = "Move, resize and fade every button and the stick. Each layout slot is saved."
	add_child(hint)
	store.touch_layout_changed.connect(refresh)
	store.input_changed.connect(refresh)
	refresh()


func button(id: StringName) -> Button:
	return _buttons[id]


const FIRE_MODE_NAMES: Array[String] = ["Manual (fire button)", "ADS on fire (fire button also aims)",
		"Auto-fire on target (fire buttons still work)"]


func refresh() -> void:
	_buttons[&"fire_mode"].text = "Fire: %s" % FIRE_MODE_NAMES[store.input.touch_fire_mode]
	_buttons[&"left_fire"].text = "Left fire button: %s" % ("On" if store.input.touch_left_fire else "Off")
	_buttons[&"slot"].text = "HUD layout: %d of %d" % [store.touch_slot + 1, UserSettings.TOUCH_SLOTS]
	_buttons[&"edit"].text = "Edit layout %d…" % (store.touch_slot + 1)
	_buttons[&"reset"].text = "Reset layout %d to default" % (store.touch_slot + 1)


func _on_pressed(id: StringName) -> void:
	match id:
		&"fire_mode":
			store.input.touch_fire_mode = ((store.input.touch_fire_mode + 1) % FIRE_MODE_NAMES.size()) \
					as InputSettings.TouchFireMode
			store.commit_input()
		&"left_fire":
			store.input.touch_left_fire = not store.input.touch_left_fire
			store.commit_input()
		&"slot":
			store.set_touch_slot((store.touch_slot + 1) % UserSettings.TOUCH_SLOTS)
		&"edit":
			edit_requested.emit()
		&"reset":
			store.store_touch_layout(store.touch_slot, UserSettings.DEFAULT_TOUCH)
