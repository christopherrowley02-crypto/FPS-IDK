class_name ControllerLayout
extends Resource
## A controller preset: which button or trigger performs each action. Remapping
## edits these dictionaries.

const ACTIONS: Array[StringName] = [&"fire", &"ads", &"jump", &"crouch", &"sprint", &"reload", &"swap"]
## Actions added after bindings were first saved (Milestone 2). Older files lack them;
## loading gives them their default input.
const ADDED_LATER: Array[StringName] = [&"fire", &"reload", &"swap"]

@export var display_name: String = ""
## Action -> JoyButton.
@export var buttons: Dictionary[StringName, int] = {}
## Action -> JoyAxis (a trigger: JOY_AXIS_TRIGGER_LEFT or JOY_AXIS_TRIGGER_RIGHT).
@export var triggers: Dictionary[StringName, int] = {}


func action_for_button(button: int) -> StringName:
	for action: StringName in buttons:
		if buttons[action] == button:
			return action
	return &""


func action_for_trigger(axis: int) -> StringName:
	for action: StringName in triggers:
		if triggers[action] == axis:
			return action
	return &""


func is_bound(action: StringName) -> bool:
	return buttons.has(action) or triggers.has(action)
