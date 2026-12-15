class_name GameMenu
extends Control
## In-game menu for the test levels: the two loadout weapons, Settings (controller
## bindings, touch HUD layouts, look options; saved), back to start, plus options a
## level adds (add_level_option). Opens with Tab, the controller's Start button or the
## ≡ touch button. Every option is a button, so a controller navigates it with the
## d-pad and A/Cross (focus is visible) and touch taps it. While open, the player's
## input is suspended.

signal reset_requested

const OPTIONS: Array[StringName] = [&"weapon_1", &"weapon_2", &"settings", &"reset"]
const CLOSE: StringName = &"close"

@export var title_text: String = "Menu"

var player: LocalPlayer
var _panel: PanelContainer
var _box: VBoxContainer
var _title: Label
var _menu_button: Button
var _buttons: Dictionary[StringName, Button] = {}
## Level options: id -> [label Callable () -> String, action Callable ()].
var _level_options: Dictionary[StringName, Array] = {}
var settings_menu: SettingsMenu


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
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(460, 0)
	_panel.add_child(_box)
	_title = Label.new()
	_title.text = title_text
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_title)
	for id: StringName in OPTIONS:
		_add_button(id)
	_add_button(CLOSE)
	_panel.hide()
	settings_menu = SettingsMenu.new()
	add_child(settings_menu)
	settings_menu.closed.connect(_on_settings_closed)
	_refresh()


func is_open() -> bool:
	return _panel.visible or settings_menu.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


## Opens the menu with option `focus` selected.
func open(focus: StringName = OPTIONS[0]) -> void:
	_panel.show()
	_refresh()
	_panel.reset_size()
	_panel.position = (size - _panel.size) * 0.5
	if player != null:
		player.touch.release_all()
		player.input.set_suspended(true)
	_buttons[focus].grab_focus()


## Replaces the title line (empty: back to title_text).
func set_title(text: String) -> void:
	_title.text = text if not text.is_empty() else title_text


func close() -> void:
	if settings_menu.visible:
		settings_menu.close()
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_panel.hide()
	if player != null:
		player.input.set_suspended(false)


func button(id: StringName) -> Button:
	return _buttons[id]


## Adds a level-specific option above Close. `label` returns its text; `action` runs
## when it is pressed (the menu stays open unless the action closes it).
func add_level_option(id: StringName, label: Callable, action: Callable) -> void:
	_level_options[id] = [label, action]
	var b: Button = _add_button(id)
	_box.move_child(b, _buttons[CLOSE].get_index())
	b.disabled = player == null
	_refresh()


func _add_button(id: StringName) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, 52)
	b.disabled = true
	b.pressed.connect(_on_pressed.bind(id))
	_box.add_child(b)
	_buttons[id] = b
	return b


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


func _on_pressed(id: StringName) -> void:
	if player == null:
		return
	match id:
		&"weapon_1", &"weapon_2":
			_cycle_weapon(0 if id == &"weapon_1" else 1)
		&"settings":
			_panel.hide()
			settings_menu.open()
		&"reset":
			reset_requested.emit()
			close()
		CLOSE:
			close()
		_:
			(_level_options[id][1] as Callable).call()
	_refresh()


## Next weapon for loadout slot `slot`, skipping the one in the other slot. The
## change applies on the next tick.
func _cycle_weapon(slot: int) -> void:
	var choices: int = player.weapon_choices.size()
	var picks: Array[int] = [_pick(0), _pick(1)]
	var other: int = picks[1 - slot]
	var next: int = picks[slot]
	for i: int in choices:
		next = (next + 1) % choices
		if next != other:
			break
	picks[slot] = next
	player.choose_loadout(picks[0], picks[1])


## The weapon chosen for `slot`: a pending change if there is one, else the current one.
func _pick(slot: int) -> int:
	var pending: Array[WeaponConfig] = player.combat.pending_loadout()
	var weapons: Array[WeaponConfig] = pending if not pending.is_empty() else player.combat.loadout
	return maxi(0, player.weapon_choices.find(weapons[slot]))


func _refresh() -> void:
	if _buttons.is_empty() or player == null:
		return
	for slot: int in 2:
		var w: WeaponConfig = player.weapon_choices[_pick(slot)]
		_buttons[OPTIONS[slot]].text = "Weapon %d: %s" % [slot + 1, w.display_name]
	_buttons[&"settings"].text = "Settings…"
	_buttons[&"reset"].text = "Back to start"
	_buttons[CLOSE].text = "Close"
	for id: StringName in _level_options:
		_buttons[id].text = (_level_options[id][0] as Callable).call()


func _on_settings_closed() -> void:
	if player == null:
		return
	_panel.show()
	_buttons[&"settings"].grab_focus()


## Called by the level once the player exists.
func set_player(p: LocalPlayer) -> void:
	player = p
	for b: Button in _buttons.values():
		b.disabled = false
	_refresh()
