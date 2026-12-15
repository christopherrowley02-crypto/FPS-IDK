class_name ButtonGlyph
extends Control
## A controller prompt drawn as shapes (placeholder art, see docs/ASSETS_NEEDED.md):
## Xbox letters in coloured circles, PlayStation ✕ ○ □ △, and position dots for
## generic pads. Shoulders, triggers, sticks and menu buttons are labelled pills.

## A JoyButton, or -1 when `axis` is used.
@export var button: int = -1
## A JoyAxis (triggers, or a whole stick via JOY_AXIS_LEFT_X / JOY_AXIS_RIGHT_X), or -1.
@export var axis: int = -1
@export var family: InputDeviceTracker.GlyphFamily = InputDeviceTracker.GlyphFamily.XBOX

const FACE: Array[int] = [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]
const XBOX_COLORS: Array[Color] = [Color("5fbf3f"), Color("e5463b"), Color("3b8fe5"), Color("f2c230")]
const PS_COLORS: Array[Color] = [Color("7ea6e0"), Color("e06666"), Color("d98ec6"), Color("5fcfa8")]


func _init() -> void:
	custom_minimum_size = Vector2(30, 30)


func show_prompt(new_button: int, new_axis: int, new_family: InputDeviceTracker.GlyphFamily) -> void:
	button = new_button
	axis = new_axis
	family = new_family
	var text: String = label_text()
	custom_minimum_size = Vector2(30.0 if text == "" else maxf(30.0, 12.0 + text.length() * 9.0), 30.0)
	queue_redraw()


## Text shown in a pill, or "" for face buttons drawn as shapes.
func label_text() -> String:
	var ps: bool = family == InputDeviceTracker.GlyphFamily.PLAYSTATION
	var xbox: bool = family == InputDeviceTracker.GlyphFamily.XBOX
	if axis >= 0:
		match axis:
			JOY_AXIS_TRIGGER_LEFT:
				return "LT" if xbox else "L2"
			JOY_AXIS_TRIGGER_RIGHT:
				return "RT" if xbox else "R2"
			# Whole sticks read L / R on every pad; "LS" / "RS" are Xbox stick clicks.
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
				return "L"
			JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
				return "R"
		return "AXIS %d" % axis
	if FACE.has(button):
		return ""
	match button:
		JOY_BUTTON_LEFT_SHOULDER:
			return "LB" if xbox else "L1"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "RB" if xbox else "R1"
		JOY_BUTTON_LEFT_STICK:
			return "LS" if xbox else "L3"
		JOY_BUTTON_RIGHT_STICK:
			return "RS" if xbox else "R3"
		JOY_BUTTON_START:
			return "MENU" if xbox else ("OPTIONS" if ps else "START")
		JOY_BUTTON_BACK:
			return "VIEW" if xbox else ("CREATE" if ps else "SELECT")
		JOY_BUTTON_DPAD_UP:
			return "D↑"
		JOY_BUTTON_DPAD_DOWN:
			return "D↓"
		JOY_BUTTON_DPAD_LEFT:
			return "D←"
		JOY_BUTTON_DPAD_RIGHT:
			return "D→"
	return "B%d" % button


func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5 - 1.0
	var c: Vector2 = size * 0.5
	var text: String = label_text()
	var font: Font = ThemeDB.fallback_font
	if text != "":
		var pill: Rect2 = Rect2(Vector2.ZERO, size).grow(-1.0)
		draw_rect(pill, Color(0.12, 0.13, 0.15, 0.9))
		draw_rect(pill, Color(0.9, 0.9, 0.9), false, 1.5)
		var ts: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
		draw_string(font, c + Vector2(-ts.x * 0.5, 5.0), text, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
		return
	var i: int = FACE.find(button)
	match family:
		InputDeviceTracker.GlyphFamily.XBOX:
			draw_circle(c, r, XBOX_COLORS[i])
			var letter: String = ["A", "B", "X", "Y"][i]
			var ls: Vector2 = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_CENTER, -1, 16)
			draw_string(font, c + Vector2(-ls.x * 0.5, 6.0), letter, HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color.BLACK)
		InputDeviceTracker.GlyphFamily.PLAYSTATION:
			draw_circle(c, r, Color(0.12, 0.13, 0.15, 0.95))
			_draw_ps_symbol(i, c, r * 0.5, PS_COLORS[i])
		_:
			draw_circle(c, r, Color(0.12, 0.13, 0.15, 0.95))
			# Four dots in a diamond: south, east, west, north; the pressed one is filled.
			var spots: Array[Vector2] = [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]
			for k: int in 4:
				var p: Vector2 = c + spots[k] * r * 0.55
				if k == i:
					draw_circle(p, r * 0.25, Color.WHITE)
				else:
					draw_arc(p, r * 0.22, 0.0, TAU, 16, Color(1, 1, 1, 0.6), 1.5, true)


func _draw_ps_symbol(index: int, c: Vector2, s: float, color: Color) -> void:
	match index:
		0:  # cross
			draw_line(c + Vector2(-s, -s), c + Vector2(s, s), color, 2.5, true)
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), color, 2.5, true)
		1:  # circle
			draw_arc(c, s, 0.0, TAU, 24, color, 2.5, true)
		2:  # square
			draw_rect(Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0), color, false, 2.5)
		3:  # triangle
			var pts: PackedVector2Array = [c + Vector2(0, -s * 1.1), c + Vector2(s, s * 0.8), c + Vector2(-s, s * 0.8),
					c + Vector2(0, -s * 1.1)]
			draw_polyline(pts, color, 2.5, true)
