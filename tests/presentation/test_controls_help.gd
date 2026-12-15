extends TestCase
## The on-screen controls list follows the device in use, shows the right glyphs for
## the pad's family and follows the controller preset.

const HelpScript: GDScript = preload("res://src/ui/hud/controls_help.gd")
const CollectorScene: PackedScene = preload("res://src/input/local_input_collector.tscn")

var _help: ControlsHelp
var _collector: LocalInputCollector
var _tracker: InputDeviceTracker


func before_each() -> void:
	_tracker = get_node(^"/root/ActiveInput") as InputDeviceTracker
	_collector = CollectorScene.instantiate() as LocalInputCollector
	add_child(_collector)
	_help = HelpScript.new() as ControlsHelp
	_help.collector = _collector
	add_child(_help)


func after_each() -> void:
	_note_key()
	_tracker.glyph_family = InputDeviceTracker.GlyphFamily.XBOX
	_help.free()
	_collector.free()


func _note_key() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	_tracker.note_event(key)


func _note_pad() -> void:
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.device = 0
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	_tracker.note_event(press)


func _note_touch() -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	_tracker.note_event(touch)


func _joined() -> String:
	return "\n".join(_help.row_texts())


func test_keyboard_rows_name_the_bound_keys() -> void:
	_note_key()
	var text: String = _joined()
	assert_true(text.contains("W/A/S/D: Move"), text)
	assert_true(text.contains("Shift: Sprint"), text)
	assert_true(text.contains("Space: Jump"), text)
	assert_true(text.contains("C: Crouch"), text)


func test_switches_instantly_to_controller_and_touch_rows() -> void:
	_note_pad()
	assert_true(_joined().contains("Aim down sights"), "controller rows: " + _joined())
	assert_false(_joined().contains("Space"), "no keyboard rows")
	_note_touch()
	assert_true(_joined().contains("drag to move"), "touch rows: " + _joined())
	_note_key()
	assert_true(_joined().contains("Space: Jump"), "back to keyboard: " + _joined())


func test_glyphs_follow_the_pad_family() -> void:
	_note_pad()
	_tracker.glyph_family = InputDeviceTracker.GlyphFamily.XBOX
	_help.refresh()
	assert_true(_joined().contains("[A] Jump"), _joined())
	assert_true(_joined().contains("[L] Move"), _joined())
	assert_true(_joined().contains("[LS] Sprint"), "Xbox names the stick click LS: " + _joined())
	_tracker.glyph_family = InputDeviceTracker.GlyphFamily.PLAYSTATION
	_help.refresh()
	assert_true(_joined().contains("[Cross] Jump"), _joined())
	assert_true(_joined().contains("[L3] Sprint"), _joined())
	_tracker.glyph_family = InputDeviceTracker.GlyphFamily.GENERIC
	_help.refresh()
	assert_true(_joined().contains("[South] Jump"), _joined())


func test_rows_follow_the_controller_preset() -> void:
	_note_pad()
	var names: PackedStringArray = []
	for i: int in _collector.layouts.size():
		_collector.set_layout(i)
		_help.refresh()
		var text: String = _joined()
		names.append(_collector.layout().display_name)
		assert_true(text.contains("Preset: %s" % _collector.layout().display_name), text)
	assert_eq(names.size(), 3, "Default, Tactical and Bumper Jumper")
	_collector.set_layout(1)
	_tracker.glyph_family = InputDeviceTracker.GlyphFamily.XBOX
	_help.refresh()
	assert_true(_joined().contains("[RS] Crouch"), "Tactical puts crouch on the right stick click: " + _joined())
