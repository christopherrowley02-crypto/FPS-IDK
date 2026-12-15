class_name ControlsHelp
extends PanelContainer
## Lists the controls for the device in use, with the right prompt glyphs for the
## active pad and preset. Switches the moment another device is used.

var collector: LocalInputCollector
var _rows: VBoxContainer
var _tracker: InputDeviceTracker


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 4)
	add_child(_rows)
	_tracker = get_node_or_null(^"/root/ActiveInput") as InputDeviceTracker
	if _tracker != null:
		_tracker.device_changed.connect(func(_kind: InputDeviceTracker.Kind) -> void: refresh())
		_tracker.glyph_family_changed.connect(func(_family: InputDeviceTracker.GlyphFamily) -> void: refresh())
	refresh()


## Rows currently shown, as plain text (tests, accessibility).
func row_texts() -> PackedStringArray:
	var out: PackedStringArray = []
	for row: Node in _rows.get_children():
		var parts: PackedStringArray = []
		for child: Node in row.get_children():
			if child is Label:
				parts.append((child as Label).text)
			elif child is ButtonGlyph:
				var g: ButtonGlyph = child as ButtonGlyph
				parts.append("[%s]" % (g.label_text() if g.label_text() != "" else _face_name(g)))
		out.append(" ".join(parts))
	return out


func refresh() -> void:
	if _rows == null:
		return
	for row: Node in _rows.get_children():
		row.queue_free()
		_rows.remove_child(row)
	var kind: InputDeviceTracker.Kind = _tracker.kind if _tracker != null else InputDeviceTracker.Kind.KEYBOARD_MOUSE
	match kind:
		InputDeviceTracker.Kind.CONTROLLER:
			_controller_rows()
		InputDeviceTracker.Kind.TOUCH:
			_text_row("Left side: drag to move · push past ▲ to lock sprint · flick ▲ again: tactical sprint")
			_text_row("Right side: drag to look · fire (drag it to aim too) · ADS toggles")
			_text_row("Jump · crouch (slide while sprinting) · reload · swap weapon")
			_text_row("≡ (top right): menu")
		_:
			_key_row(["move_forward", "move_left", "move_back", "move_right"], "Move")
			_text_row("Mouse: look (click to capture, Esc to release)")
			_key_row(["sprint"], "Sprint (hold) · tap twice: tactical sprint")
			_key_row(["jump"], "Jump · mantle by jumping at a ledge")
			_key_row(["crouch"], "Crouch · slide while sprinting")
			_text_row("Left mouse: fire · right mouse: aim down sights")
			_key_row(["reload"], "Reload")
			_key_row(["swap"], "Swap weapon (or mouse wheel)")
			_text_row("Tab: menu")


func _controller_rows() -> void:
	var fam: InputDeviceTracker.GlyphFamily = _tracker.glyph_family
	var layout: ControllerLayout = collector.layout() if collector != null else null
	_glyph_row(-1, JOY_AXIS_LEFT_X, fam, "Move")
	_glyph_row(-1, JOY_AXIS_RIGHT_X, fam, "Look")
	if layout != null:
		_glyph_row(int(layout.buttons.get(&"sprint", -1)), -1, fam, "Sprint · click again: tactical sprint")
		_glyph_row(int(layout.buttons.get(&"jump", -1)), -1, fam, "Jump · mantle")
		_glyph_row(int(layout.buttons.get(&"crouch", -1)), -1, fam, "Crouch · slide while sprinting")
		for action: StringName in [&"fire", &"ads", &"reload", &"swap"]:
			_glyph_row(int(layout.buttons.get(action, -1)), int(layout.triggers.get(action, -1)), fam,
					ControllerSettingsTab.ACTION_NAMES[action])
		_text_row("Preset: %s" % layout.display_name)
	_glyph_row(JOY_BUTTON_START, -1, fam, "Menu")


func _glyph_row(button: int, axis: int, fam: InputDeviceTracker.GlyphFamily, text: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var glyph: ButtonGlyph = ButtonGlyph.new()
	glyph.show_prompt(button, axis, fam)
	row.add_child(glyph)
	var label: Label = Label.new()
	label.text = text
	row.add_child(label)
	_rows.add_child(row)


func _key_row(actions: Array[String], text: String) -> void:
	var keys: PackedStringArray = []
	for action: String in actions:
		keys.append(key_label(StringName(action)))
	_text_row("%s: %s" % ["/".join(keys), text])


func _text_row(text: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = text
	row.add_child(label)
	_rows.add_child(row)


## Display servers that can map a physical key to the label in the user's keyboard
## layout (DisplayServer.keyboard_get_label_from_physical is only implemented there).
const LAYOUT_AWARE_DISPLAY_SERVERS: PackedStringArray = ["Windows", "macOS", "X11", "Wayland"]


## The first keyboard key bound to `action`: its label in the user's keyboard layout
## where the platform can tell, otherwise the US QWERTY name of the physical key.
static func key_label(action: StringName) -> String:
	for ev: InputEvent in InputMap.action_get_events(action):
		var key: InputEventKey = ev as InputEventKey
		if key != null:
			var code: Key = key.physical_keycode
			if DisplayServer.get_name() in LAYOUT_AWARE_DISPLAY_SERVERS:
				code = DisplayServer.keyboard_get_label_from_physical(code)
			return OS.get_keycode_string(code)
	return "?"


func _face_name(g: ButtonGlyph) -> String:
	var i: int = ButtonGlyph.FACE.find(g.button)
	match g.family:
		InputDeviceTracker.GlyphFamily.XBOX:
			return ["A", "B", "X", "Y"][i]
		InputDeviceTracker.GlyphFamily.PLAYSTATION:
			return ["Cross", "Circle", "Square", "Triangle"][i]
	return ["South", "East", "West", "North"][i]
