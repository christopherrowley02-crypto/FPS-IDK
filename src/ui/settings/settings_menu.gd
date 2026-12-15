class_name SettingsMenu
extends Control
## Settings: Controller (presets and press-to-bind), Touch (fire mode, HUD layout slots
## and the editor) and Look (1–100 sensitivities per device, acceleration, zoom,
## deadzones, curve, gyro, invert Y, vibration). Every change is saved
## at once by the `Settings` autoload. Navigable with touch, mouse, keyboard and
## controller: LB / RB switch tabs, B / Circle / Esc goes back.

signal closed

## Gap between the panel and the edges of the screen's safe area.
const SCREEN_MARGIN: float = 16.0

var store: UserSettings
var tabs: TabContainer
var controller_tab: ControllerSettingsTab
var touch_tab: TouchSettingsTab
var look_tab: LookSettingsTab
var editor: TouchLayoutEditor
var _panel: PanelContainer
var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(&"touch_blockers")
	add_to_group(DebugOverlay.STEP_ASIDE_GROUP)
	store = get_node(^"/root/Settings") as UserSettings
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.12)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	_panel.add_theme_stylebox_override(&"panel", style)
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	_panel.add_child(box)
	var title: Label = Label.new()
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 400)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	controller_tab = ControllerSettingsTab.new(store)
	tabs.add_child(controller_tab)
	touch_tab = TouchSettingsTab.new(store)
	tabs.add_child(touch_tab)
	look_tab = LookSettingsTab.new(store)
	tabs.add_child(look_tab)
	tabs.tab_changed.connect(func(_tab: int) -> void: _focus_tab())
	touch_tab.edit_requested.connect(_open_editor)
	_back = Button.new()
	_back.text = "Back"
	_back.custom_minimum_size = Vector2(0, SettingsRows.ROW_HEIGHT)
	_back.pressed.connect(close)
	box.add_child(_back)
	editor = TouchLayoutEditor.new()
	add_child(editor)
	editor.finished.connect(_on_editor_finished)
	resized.connect(func() -> void:
		if visible:
			place_panel())
	hide()


func open() -> void:
	show()
	_panel.show()
	controller_tab.refresh()
	touch_tab.refresh()
	look_tab.refresh()
	place_panel()
	_focus_tab()


## Centres the panel in the safe area, as tall as the area allows, so every tab
## gets the same space and the Look tab's scroll list fills it.
func place_panel() -> void:
	var area: Rect2 = SafeArea.rect(self)
	_panel.reset_size()
	var fit: Vector2 = _panel.get_combined_minimum_size()
	_panel.size = Vector2(fit.x, maxf(fit.y, area.size.y - 2.0 * SCREEN_MARGIN))
	_panel.position = area.position + (area.size - _panel.size) * 0.5


func close() -> void:
	controller_tab.cancel_listen()
	if editor.visible:
		editor.hide()
	hide()
	closed.emit()


func show_tab(index: int) -> void:
	tabs.current_tab = wrapi(index, 0, tabs.get_tab_count())


func _focus_tab() -> void:
	var first: Control = SettingsRows.first_focusable(tabs.get_current_tab_control())
	if first != null:
		first.grab_focus()


func _input(event: InputEvent) -> void:
	if not visible or editor.visible:
		return
	if controller_tab.handle_capture(event):
		get_viewport().set_input_as_handled()
		return
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button != null and button.pressed and (button.button_index == JOY_BUTTON_LEFT_SHOULDER
			or button.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		show_tab(tabs.current_tab + (1 if button.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _open_editor() -> void:
	_panel.hide()
	editor.edit(store, store.touch_slot)


func _on_editor_finished(_saved: bool) -> void:
	_panel.show()
	touch_tab.refresh()
	touch_tab.button(&"edit").grab_focus()
