class_name InputDeviceTracker
extends Node
## Autoload `ActiveInput`: which kind of device the player is using right now, the
## active gamepad and its prompt-glyph family. The touch HUD hides while a controller
## or keyboard is in use and returns on the next touch. Joypads can be plugged in or
## out at any time.

signal device_changed(kind: Kind)
signal glyph_family_changed(family: GlyphFamily)
signal joypad_disconnected(device: int)

enum Kind { KEYBOARD_MOUSE, TOUCH, CONTROLLER }
enum GlyphFamily { XBOX, PLAYSTATION, GENERIC }

## Stick or trigger travel that counts as picking up the controller (above drift).
const ACTIVITY_THRESHOLD: float = 0.35
const SONY_VENDOR_ID: int = 0x054C
const MICROSOFT_VENDOR_ID: int = 0x045E

var kind: Kind = Kind.KEYBOARD_MOUSE
## Joypad device id last used, or -1.
var joypad: int = -1
var glyph_family: GlyphFamily = GlyphFamily.XBOX


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	kind = Kind.TOUCH if is_touch_platform() else Kind.KEYBOARD_MOUSE
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.is_empty():
		_use_joypad(pads[0])


static func is_touch_platform() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _input(event: InputEvent) -> void:
	note_event(event)


## Updates the active device from one input event.
func note_event(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_set_kind(Kind.TOUCH)
	elif event is InputEventJoypadButton:
		if event.is_pressed():
			_use_joypad(event.device)
			_set_kind(Kind.CONTROLLER)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) >= ACTIVITY_THRESHOLD:
			_use_joypad(event.device)
			_set_kind(Kind.CONTROLLER)
	elif event is InputEventKey:
		if event.is_pressed():
			_set_kind(Kind.KEYBOARD_MOUSE)
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		# Mouse events emulated from touches carry DEVICE_ID_EMULATION.
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_set_kind(Kind.KEYBOARD_MOUSE)


func _set_kind(new_kind: Kind) -> void:
	if kind != new_kind:
		kind = new_kind
		device_changed.emit(kind)


func _use_joypad(device: int) -> void:
	joypad = device
	var family: GlyphFamily = family_for(Input.get_joy_name(device), Input.get_joy_info(device))
	if family != glyph_family:
		glyph_family = family
		glyph_family_changed.emit(family)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		if joypad < 0:
			_use_joypad(device)
		return
	joypad_disconnected.emit(device)
	if device == joypad:
		var pads: Array[int] = Input.get_connected_joypads()
		pads.erase(device)
		joypad = -1
		if not pads.is_empty():
			_use_joypad(pads[0])
		if kind == Kind.CONTROLLER:
			_set_kind(Kind.TOUCH if is_touch_platform() else Kind.KEYBOARD_MOUSE)


## Prompt style for a pad, from its SDL database name and (desktop) vendor id.
static func family_for(joy_name: String, info: Dictionary) -> GlyphFamily:
	var vendor: int = int(info.get("vendor_id", 0))
	if vendor == SONY_VENDOR_ID:
		return GlyphFamily.PLAYSTATION
	if vendor == MICROSOFT_VENDOR_ID:
		return GlyphFamily.XBOX
	var n: String = joy_name.to_lower()
	for hint: String in ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5", "sony"]:
		if n.contains(hint):
			return GlyphFamily.PLAYSTATION
	for hint: String in ["xbox", "xinput", "microsoft"]:
		if n.contains(hint):
			return GlyphFamily.XBOX
	return GlyphFamily.GENERIC
