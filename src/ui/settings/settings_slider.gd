class_name SettingsSlider
extends HBoxContainer
## A settings row with a name, a slider and its value. The slider takes focus, so a
## controller moves between rows with the d-pad up/down and changes the value with
## left/right; touch and mouse drag it or tap the track.

signal changed(value: float)

const NAME_WIDTH: float = 250.0
const VALUE_WIDTH: float = 64.0

var slider: HSlider
var _name: Label
var _value: Label
var _format: Callable


## A row under `parent`: `title`, a slider from `low` to `high` in `step`s, and the
## value shown by `format` (float -> String). `on_change` gets each new value.
static func create(parent: Control, title: String, low: float, high: float, step: float, format: Callable,
		on_change: Callable) -> SettingsSlider:
	var row: SettingsSlider = SettingsSlider.new()
	row._format = format
	row.custom_minimum_size = Vector2(0, SettingsRows.ROW_HEIGHT)
	row._name = Label.new()
	row._name.text = title
	row._name.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	row._name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(row._name)
	row.slider = HSlider.new()
	row.slider.min_value = low
	row.slider.max_value = high
	row.slider.step = step
	row.slider.scrollable = false
	row.slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.slider.size_flags_vertical = Control.SIZE_FILL
	row.slider.focus_mode = Control.FOCUS_ALL
	row.add_child(row.slider)
	row._value = Label.new()
	row._value.custom_minimum_size = Vector2(VALUE_WIDTH, 0)
	row._value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row._value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(row._value)
	row.slider.value_changed.connect(row._on_value_changed)
	row.changed.connect(on_change)
	parent.add_child(row)
	return row


## Shows `v` without reporting a change (loading the saved value).
func set_value_quiet(v: float) -> void:
	slider.set_value_no_signal(v)
	_value.text = _format.call(slider.value)


func value() -> float:
	return slider.value


## The value as shown, e.g. "50" or "Off".
func value_text() -> String:
	return _value.text


func _on_value_changed(v: float) -> void:
	_value.text = _format.call(v)
	changed.emit(v)
