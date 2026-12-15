class_name UserSettings
extends Node
## The player's saved settings (autoload `Settings`): input settings, controller
## bindings and the touch HUD layout slots. Loaded from user://settings.cfg at start
## and saved after every change. Defaults come from the data resources below.
##
## Objects handed out here (`input`, `controller_layout`, each touch slot) keep their
## identity for the whole run: changes are copied into them, so holders never go stale.

signal input_changed
signal controller_layout_changed
signal touch_layout_changed

const DEFAULT_PATH: String = "user://settings.cfg"
const TOUCH_SLOTS: int = 3
const DEFAULT_INPUT: InputSettings = preload("res://data/input/input_settings.tres")
const DEFAULT_TOUCH: TouchLayout = preload("res://data/input/touch_layout.tres")
const PRESETS: Array[ControllerLayout] = [
	preload("res://data/input/controller_layouts/default.tres"),
	preload("res://data/input/controller_layouts/tactical.tres"),
	preload("res://data/input/controller_layouts/bumper_jumper.tres"),
]
## Name shown when the bindings match no preset.
const CUSTOM_NAME: String = "Custom"
## Never bindable: Start opens menus on every pad.
const RESERVED_BUTTONS: Array[int] = [JOY_BUTTON_START, JOY_BUTTON_GUIDE]
## Touch layout fields the HUD editor changes (and the only ones saved).
const TOUCH_SAVED_FIELDS: Array[StringName] = [&"buttons", &"stick_zone", &"stick_radius", &"opacity"]

## Where settings are saved; "" keeps them in memory only (tests).
var storage_path: String = DEFAULT_PATH
var input: InputSettings = InputSettings.new()
var controller_layout: ControllerLayout = ControllerLayout.new()
var touch_layouts: Array[TouchLayout] = []
var touch_slot: int = 0


func _init() -> void:
	for i: int in TOUCH_SLOTS:
		touch_layouts.append(TouchLayout.new())
	reset_to_defaults()


func _ready() -> void:
	load_saved()


## Puts every setting back to the shipped defaults (does not save).
func reset_to_defaults() -> void:
	copy_resource(DEFAULT_INPUT, input)
	copy_resource(PRESETS[0], controller_layout)
	for layout: TouchLayout in touch_layouts:
		copy_resource(DEFAULT_TOUCH, layout)
	touch_slot = 0
	input_changed.emit()
	controller_layout_changed.emit()
	touch_layout_changed.emit()


## Copies every script property of `from` into `to` (same script), duplicating
## containers so the two never share a dictionary or array.
static func copy_resource(from: Resource, to: Resource) -> void:
	for prop: Dictionary in from.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = from.get(prop["name"])
		if value is Dictionary:
			var target: Dictionary = to.get(prop["name"])
			target.clear()
			target.merge(value as Dictionary)
		elif value is Array:
			var target_array: Array = to.get(prop["name"])
			target_array.assign(value as Array)
		else:
			to.set(prop["name"], value)


# --- Input settings ----------------------------------------------------------------

## Call after changing fields of `input`: tells listeners and saves.
func commit_input() -> void:
	input_changed.emit()
	save()


# --- Controller bindings -------------------------------------------------------------

## Index into PRESETS of the preset the current bindings match, or -1 if custom.
func controller_preset_index() -> int:
	for i: int in PRESETS.size():
		if PRESETS[i].buttons == controller_layout.buttons and PRESETS[i].triggers == controller_layout.triggers:
			return i
	return -1


func controller_layout_name() -> String:
	var index: int = controller_preset_index()
	return PRESETS[index].display_name if index >= 0 else CUSTOM_NAME


func apply_controller_preset(index: int) -> void:
	copy_resource(PRESETS[clampi(index, 0, PRESETS.size() - 1)], controller_layout)
	controller_layout_changed.emit()
	save()


## True if `button` may be bound to an action.
static func is_bindable_button(button: int) -> bool:
	return button >= 0 and button < JOY_BUTTON_SDL_MAX and not RESERVED_BUTTONS.has(button)


static func is_bindable_trigger(axis: int) -> bool:
	return axis == JOY_AXIS_TRIGGER_LEFT or axis == JOY_AXIS_TRIGGER_RIGHT


## Binds `action` to a button (`is_trigger` false) or a trigger axis. If another
## action already uses that input, the two swap, so every action stays bound.
## Returns the action that was swapped, or &"".
func bind_controller(action: StringName, input_index: int, is_trigger: bool) -> StringName:
	if not ControllerLayout.ACTIONS.has(action):
		push_error("UserSettings: unknown action %s" % action)
		return &""
	if (is_trigger and not is_bindable_trigger(input_index)) or (not is_trigger and not is_bindable_button(input_index)):
		push_error("UserSettings: input %d cannot be bound" % input_index)
		return &""
	var layout: ControllerLayout = controller_layout
	var other: StringName = layout.action_for_trigger(input_index) if is_trigger else layout.action_for_button(input_index)
	var old_is_trigger: bool = layout.triggers.has(action)
	var old_index: int = layout.triggers[action] if old_is_trigger else int(layout.buttons.get(action, -1))
	_unbind(layout, action)
	if other != &"" and other != action:
		_unbind(layout, other)
		if old_index >= 0:
			_set_binding(layout, other, old_index, old_is_trigger)
	_set_binding(layout, action, input_index, is_trigger)
	layout.display_name = controller_layout_name()
	controller_layout_changed.emit()
	save()
	return other if other != action else &""


static func _unbind(layout: ControllerLayout, action: StringName) -> void:
	layout.buttons.erase(action)
	layout.triggers.erase(action)


static func _set_binding(layout: ControllerLayout, action: StringName, index: int, is_trigger: bool) -> void:
	if is_trigger:
		layout.triggers[action] = index
	else:
		layout.buttons[action] = index


# --- Touch layouts ---------------------------------------------------------------------

## The touch layout in use.
func touch_layout() -> TouchLayout:
	return touch_layouts[touch_slot]


func set_touch_slot(slot: int) -> void:
	touch_slot = clampi(slot, 0, TOUCH_SLOTS - 1)
	touch_layout_changed.emit()
	save()


## Stores an edited layout into `slot` (the HUD editor's Save).
func store_touch_layout(slot: int, edited: TouchLayout) -> void:
	copy_resource(edited, touch_layouts[clampi(slot, 0, TOUCH_SLOTS - 1)])
	touch_layout_changed.emit()
	save()


# --- Disk ------------------------------------------------------------------------------

func save() -> void:
	if storage_path == "":
		return
	var cfg: ConfigFile = ConfigFile.new()
	for prop: Dictionary in input.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			cfg.set_value("input", prop["name"], input.get(prop["name"]))
	cfg.set_value("controller", "buttons", controller_layout.buttons)
	cfg.set_value("controller", "triggers", controller_layout.triggers)
	cfg.set_value("touch", "slot", touch_slot)
	for i: int in TOUCH_SLOTS:
		for field: StringName in TOUCH_SAVED_FIELDS:
			cfg.set_value("touch_%d" % i, field, touch_layouts[i].get(field))
	var err: Error = cfg.save(storage_path)
	if err != OK:
		push_error("UserSettings: could not save %s (error %d)" % [storage_path, err])


## Loads saved settings over the defaults. Missing or unreadable values keep their
## defaults, and touch buttons added since the layout was saved get their default place.
func load_saved() -> void:
	if storage_path == "" or not FileAccess.file_exists(storage_path):
		return
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(storage_path) != OK:
		push_warning("UserSettings: %s is unreadable; using defaults" % storage_path)
		return
	for prop: Dictionary in input.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = _value(cfg, "input", prop["name"])
		if value != null and typeof(value) == typeof(input.get(prop["name"])):
			input.set(prop["name"], _in_range(value, prop))
	_load_bindings(cfg)
	for i: int in TOUCH_SLOTS:
		_load_touch(cfg, "touch_%d" % i, touch_layouts[i])
	var slot: Variant = _value(cfg, "touch", "slot")
	if slot is int:
		touch_slot = clampi(slot, 0, TOUCH_SLOTS - 1)
	input_changed.emit()
	controller_layout_changed.emit()
	touch_layout_changed.emit()


## A saved value, or null if the file does not have it.
static func _value(cfg: ConfigFile, section: String, key: String) -> Variant:
	return cfg.get_value(section, key) if cfg.has_section_key(section, key) else null


## `value` clamped to the property's export range (a hand-edited or old file cannot
## set a 1–100 scale to 500), or unchanged if it has none.
static func _in_range(value: Variant, prop: Dictionary) -> Variant:
	if int(prop["hint"]) != PROPERTY_HINT_RANGE or not (value is int or value is float):
		return value
	var bounds: PackedStringArray = str(prop["hint_string"]).split(",")
	if bounds.size() < 2:
		return value
	if value is int:
		return clampi(value, int(bounds[0]), int(bounds[1]))
	return clampf(value, float(bounds[0]), float(bounds[1]))


func _load_bindings(cfg: ConfigFile) -> void:
	var buttons: Variant = _value(cfg, "controller", "buttons")
	var triggers: Variant = _value(cfg, "controller", "triggers")
	if not (buttons is Dictionary and triggers is Dictionary):
		return
	var loaded: ControllerLayout = ControllerLayout.new()
	for key: Variant in (buttons as Dictionary):
		var action: StringName = StringName(str(key))
		var index: Variant = (buttons as Dictionary)[key]
		if ControllerLayout.ACTIONS.has(action) and index is int and is_bindable_button(index):
			loaded.buttons[action] = index
	for key: Variant in (triggers as Dictionary):
		var action: StringName = StringName(str(key))
		var index: Variant = (triggers as Dictionary)[key]
		if ControllerLayout.ACTIONS.has(action) and index is int and is_bindable_trigger(index):
			loaded.triggers[action] = index
	for action: StringName in ControllerLayout.ACTIONS:
		if loaded.is_bound(action):
			continue
		# Saved before this action existed: give it the default preset's input if that
		# is still free. Otherwise the file is incomplete or damaged: keep the defaults.
		if not ControllerLayout.ADDED_LATER.has(action):
			return
		var button: int = int(PRESETS[0].buttons.get(action, -1))
		var trigger: int = int(PRESETS[0].triggers.get(action, -1))
		if button >= 0 and loaded.action_for_button(button) == &"":
			loaded.buttons[action] = button
		elif trigger >= 0 and loaded.action_for_trigger(trigger) == &"":
			loaded.triggers[action] = trigger
		else:
			return
	controller_layout.buttons.assign(loaded.buttons)
	controller_layout.triggers.assign(loaded.triggers)
	controller_layout.display_name = controller_layout_name()


func _load_touch(cfg: ConfigFile, section: String, layout: TouchLayout) -> void:
	if not cfg.has_section(section):
		return
	var saved_buttons: Variant = _value(cfg, section, "buttons")
	if saved_buttons is Dictionary:
		for key: Variant in (saved_buttons as Dictionary):
			var action: StringName = StringName(str(key))
			var place: Variant = (saved_buttons as Dictionary)[key]
			if layout.buttons.has(action) and place is Vector3:
				layout.buttons[action] = place
	var zone: Variant = _value(cfg, section, "stick_zone")
	if zone is Rect2:
		layout.stick_zone = zone
	var radius: Variant = _value(cfg, section, "stick_radius")
	if radius is float:
		layout.stick_radius = radius
	var opacity: Variant = _value(cfg, section, "opacity")
	if opacity is float:
		layout.opacity = clampf(opacity, 0.0, 1.0)
