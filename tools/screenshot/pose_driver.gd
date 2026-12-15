class_name PoseDriver
extends Node
## Poses the scene's LocalPlayer for a screenshot (tools/screenshot.sh --pose):
## picks the loadout and holds scripted input instead of the devices.
##   hip      standing, weapon at the hip
##   ads      aiming down sights
##   fire     aiming and holding the trigger (flash, tracers, holes, hit markers)
##   hipfire  holding the trigger from the hip
##   sprint   sprinting forward
##   reload   a reload started on the first tick (fires once first, so it is tactical)
## Look direction: yaw and pitch in degrees.

var pose: String = "hip"
var weapon: int = 0
var yaw_deg: float = 0.0
var pitch_deg: float = 0.0


func _ready() -> void:
	var player: LocalPlayer = _find_player(get_tree().root)
	if player == null:
		push_error("PoseDriver: no LocalPlayer in the scene")
		return
	player.choose_loadout(weapon, (weapon + 1) % player.weapon_choices.size())
	var scripted: ScriptedInput = ScriptedInput.new()
	var yaw: float = deg_to_rad(yaw_deg)
	var pitch: float = deg_to_rad(pitch_deg)
	scripted.input = PlayerInput.make(Vector2.ZERO, yaw, 0)
	scripted.input.pitch = pitch
	match pose:
		"ads":
			scripted.input.buttons = PlayerInput.ADS
		"fire":
			scripted.input.buttons = PlayerInput.ADS | PlayerInput.FIRE
		"hipfire":
			scripted.input.buttons = PlayerInput.FIRE
		"sprint":
			scripted.input.move = Vector2(0, 1)
			scripted.input.buttons = PlayerInput.SPRINT
		"reload":
			scripted.first_tick_buttons = PlayerInput.FIRE
			scripted.input.buttons = PlayerInput.RELOAD
	player.body.input_provider = scripted
	player.input.set_view(yaw, pitch)
	player.input.set_process(false)


static func _find_player(node: Node) -> LocalPlayer:
	if node is LocalPlayer:
		return node as LocalPlayer
	for child: Node in node.get_children():
		var found: LocalPlayer = _find_player(child)
		if found != null:
			return found
	return null
