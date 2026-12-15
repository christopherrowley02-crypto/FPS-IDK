class_name MovementDebugLines
extends Node
## Adds the local player's movement state and input device to the debug overlay.

const KEYS: PackedStringArray = ["move_state", "move_timers", "input_device"]
const MODES: PackedStringArray = ["GROUND", "AIR", "SLIDE", "MANTLE"]
const STANCES: PackedStringArray = ["STAND", "CROUCH"]
const SPRINTS: PackedStringArray = ["-", "SPRINT", "TACTICAL"]
const KINDS: PackedStringArray = ["Keyboard/mouse", "Touch", "Controller"]
const FAMILIES: PackedStringArray = ["Xbox", "PlayStation", "Generic"]

var body: PlayerBody
var collector: LocalInputCollector


func _process(_delta: float) -> void:
	var overlay: Node = get_node_or_null(^"/root/DebugOverlay")
	if overlay == null or body == null:
		return
	for line: Dictionary in lines():
		overlay.call(&"set_line", line["key"], line["text"])


func lines() -> Array[Dictionary]:
	var s: MovementState = body.state
	var out: Array[Dictionary] = []
	out.append({"key": KEYS[0], "text": "Speed %.2f m/s  %s  %s  %s  ADS class %s" % [body.horizontal_speed(),
			MODES[s.mode], STANCES[s.stance], SPRINTS[s.sprint], s.weapon_class]})
	out.append({"key": KEYS[1], "text": "Tactical %.1fs  recharge %.1fs  slide chain %d  cooldown %.2fs" % [
			s.tactical_left, s.tactical_recharge_left, s.slide_chain, s.slide_cooldown_left]})
	var tracker: InputDeviceTracker = get_node_or_null(^"/root/ActiveInput") as InputDeviceTracker
	if tracker != null:
		var text: String = "Input %s" % KINDS[tracker.kind]
		if tracker.kind == InputDeviceTracker.Kind.CONTROLLER:
			text += " (%s, %s)" % [FAMILIES[tracker.glyph_family], collector.layout().display_name if collector else "-"]
		out.append({"key": KEYS[2], "text": text})
	return out


func _exit_tree() -> void:
	var overlay: Node = get_node_or_null(^"/root/DebugOverlay")
	if overlay != null:
		for key: String in KEYS:
			overlay.call(&"clear_line", key)
