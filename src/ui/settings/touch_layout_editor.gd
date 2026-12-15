class_name TouchLayoutEditor
extends Control
## The touch HUD editor (SPEC §8): drag any button or the move stick to move it, and
## use the sliders to resize the selected one and fade the whole HUD. Works on a copy;
## Save stores it into the layout slot, Cancel throws it away, Reset starts again from
## the default layout. Drag with a finger or the mouse.

signal finished(saved: bool)

const TOUCH_SCENE: PackedScene = preload("res://src/input/touch/touch_controls.tscn")
const STICK: StringName = &"_stick"
## Size ranges, as fractions of the safe area's height.
const BUTTON_RADIUS_RANGE: Vector2 = Vector2(0.04, 0.14)
const STICK_RADIUS_RANGE: Vector2 = Vector2(0.07, 0.18)
const OPACITY_RANGE: Vector2 = Vector2(0.15, 1.0)
const NAMES: Dictionary[StringName, String] = {
	&"jump": "Jump", &"crouch": "Crouch / slide", &"ads": "Aim (ADS)", STICK: "Move stick",
}

var store: UserSettings
var slot: int = 0
## The layout being edited (a copy of the slot until Save).
var working: TouchLayout = TouchLayout.new()
## Selected element: an action, STICK, or &"".
var selected: StringName = &""
var preview: TouchControls
var _overlay: Control
var _toolbar: PanelContainer
var _name_label: Label
var _size_slider: HSlider
var _opacity_slider: HSlider
var _dragging: bool = false
var _syncing: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(&"touch_blockers")
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.15)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview = TOUCH_SCENE.instantiate() as TouchControls
	preview.preview = true
	add_child(preview)
	preview.set_touch_layout(working)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	_build_toolbar()
	hide()


func _build_toolbar() -> void:
	_toolbar = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.12)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_toolbar.add_theme_stylebox_override(&"panel", style)
	add_child(_toolbar)
	var rows: VBoxContainer = VBoxContainer.new()
	_toolbar.add_child(rows)
	var top: HBoxContainer = HBoxContainer.new()
	rows.add_child(top)
	_name_label = Label.new()
	_name_label.custom_minimum_size = Vector2(170, 0)
	top.add_child(_name_label)
	top.add_child(_label("Size"))
	_size_slider = _slider(0.0, 1.0, 0.01)
	_size_slider.value_changed.connect(_on_size_changed)
	top.add_child(_size_slider)
	top.add_child(_label("Opacity"))
	_opacity_slider = _slider(OPACITY_RANGE.x, OPACITY_RANGE.y, 0.01)
	_opacity_slider.value_changed.connect(_on_opacity_changed)
	top.add_child(_opacity_slider)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	rows.add_child(actions)
	for id: StringName in [&"reset", &"cancel", &"save"]:
		var b: Button = Button.new()
		b.name = String(id).capitalize()
		b.text = {&"reset": "Reset to default", &"cancel": "Cancel", &"save": "Save"}[id]
		b.custom_minimum_size = Vector2(150, 52)
		b.pressed.connect(_on_action.bind(id))
		actions.add_child(b)


static func _label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	return l


static func _slider(lo: float, hi: float, step: float) -> HSlider:
	var s: HSlider = HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(190, 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


## Starts editing `edit_slot` of `settings_store`.
func edit(settings_store: UserSettings, edit_slot: int) -> void:
	store = settings_store
	slot = edit_slot
	UserSettings.copy_resource(store.touch_layouts[slot], working)
	selected = &""
	show()
	preview.settings_source = store.input
	preview.set_touch_layout(working)
	_sync_controls()
	(_toolbar.find_child("Save", true, false) as Button).grab_focus()


func toolbar_button(id: StringName) -> Button:
	return _toolbar.find_child(String(id).capitalize(), true, false) as Button


func size_slider() -> HSlider:
	return _size_slider


func opacity_slider() -> HSlider:
	return _opacity_slider


func _on_action(id: StringName) -> void:
	match id:
		&"reset":
			UserSettings.copy_resource(UserSettings.DEFAULT_TOUCH, working)
			_changed()
		&"cancel":
			hide()
			finished.emit(false)
		&"save":
			store.store_touch_layout(slot, working)
			hide()
			finished.emit(true)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		_on_action(&"cancel")
		get_viewport().set_input_as_handled()


# --- Selecting and dragging --------------------------------------------------------

## The element under `pos` (control pixels): a button, the stick, or &"".
func element_at(pos: Vector2) -> StringName:
	var best: StringName = &""
	var best_distance: float = INF
	for action: StringName in preview.active_buttons():
		var d: float = pos.distance_to(preview.button_center(action))
		if d <= preview.button_radius(action) + working.button_hit_slop * preview.unit() and d < best_distance:
			best = action
			best_distance = d
	if best == &"" and pos.distance_to(preview.stick_idle_center()) <= preview.stick_radius_px() * 1.2:
		best = STICK
	return best


## Moves the selected element by `delta_px`, keeping it on screen.
func move_selected(delta_px: Vector2) -> void:
	var safe: Rect2 = preview.safe_rect()
	var delta: Vector2 = delta_px / safe.size
	if selected == STICK:
		var zone: Rect2 = working.stick_zone
		zone.position = (zone.position + delta).clamp(Vector2.ZERO, Vector2.ONE - zone.size)
		working.stick_zone = zone
	elif working.buttons.has(selected):
		var b: Vector3 = working.buttons[selected]
		var margin: Vector2 = Vector2(b.z * safe.size.y / safe.size.x, b.z)
		var center: Vector2 = (Vector2(b.x, b.y) + delta).clamp(margin, Vector2.ONE - margin)
		working.buttons[selected] = Vector3(center.x, center.y, b.z)
	else:
		return
	_changed()


func select(element: StringName) -> void:
	selected = element
	_sync_controls()


func _gui_input(event: InputEvent) -> void:
	var press: InputEventMouseButton = event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		if press.pressed:
			select(element_at(press.position))
			_dragging = selected != &""
		else:
			_dragging = false
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging:
		move_selected(motion.relative)
		accept_event()


# --- Sliders -----------------------------------------------------------------------

func _on_size_changed(value: float) -> void:
	if _syncing or selected == &"":
		return
	var range_: Vector2 = STICK_RADIUS_RANGE if selected == STICK else BUTTON_RADIUS_RANGE
	var radius: float = lerpf(range_.x, range_.y, value)
	if selected == STICK:
		working.stick_radius = radius
	else:
		var b: Vector3 = working.buttons[selected]
		working.buttons[selected] = Vector3(b.x, b.y, radius)
	_changed()


func _on_opacity_changed(value: float) -> void:
	if _syncing:
		return
	working.opacity = value
	_changed()


func _sync_controls() -> void:
	_syncing = true
	_name_label.text = NAMES.get(selected, String(selected).capitalize()) if selected != &"" \
			else "Drag a control"
	_size_slider.editable = selected != &""
	if selected == STICK:
		_size_slider.value = inverse_lerp(STICK_RADIUS_RANGE.x, STICK_RADIUS_RANGE.y, working.stick_radius)
	elif working.buttons.has(selected):
		_size_slider.value = inverse_lerp(BUTTON_RADIUS_RANGE.x, BUTTON_RADIUS_RANGE.y, working.buttons[selected].z)
	_opacity_slider.value = working.opacity
	_syncing = false
	_place_toolbar()
	_overlay.queue_redraw()


func _changed() -> void:
	_sync_controls()
	preview.queue_redraw()


## Keeps the toolbar away from the selected element: top centre, or bottom centre
## when the element is in the top half.
func _place_toolbar() -> void:
	_toolbar.reset_size()
	var at_top: bool = true
	if selected == STICK:
		at_top = preview.stick_idle_center().y > size.y * 0.5
	elif working.buttons.has(selected):
		at_top = preview.button_center(selected).y > size.y * 0.5
	var x: float = (size.x - _toolbar.size.x) * 0.5
	_toolbar.position = Vector2(x, 12.0 if at_top else size.y - _toolbar.size.y - 12.0)


func _draw_overlay() -> void:
	if not visible:
		return
	var safe: Rect2 = preview.safe_rect()
	var zone: Rect2 = Rect2(safe.position + working.stick_zone.position * safe.size, working.stick_zone.size * safe.size)
	_overlay.draw_rect(zone, Color(1, 1, 1, 0.35), false, 2.0)
	var mark: Color = Color(1.0, 0.8, 0.2)
	if selected == STICK:
		_overlay.draw_arc(preview.stick_idle_center(), preview.stick_radius_px() + 6.0, 0.0, TAU, 48, mark, 3.0, true)
	elif working.buttons.has(selected):
		_overlay.draw_arc(preview.button_center(selected), preview.button_radius(selected) + 6.0, 0.0, TAU, 48, mark,
				3.0, true)
