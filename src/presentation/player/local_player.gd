class_name LocalPlayer
extends Node
## The local player's rig: the simulated PlayerBody, the devices that drive it (with
## the player's saved settings), the first-person camera, movement sound and rumble,
## and the HUD. Later milestones add
## the weapon and spawn it through the match and network code.

@onready var body: PlayerBody = $Body
@onready var input: LocalInputCollector = $Input
@onready var camera: FirstPersonCamera = $Camera
@onready var audio: MovementAudio = $Audio
@onready var rumble: ControllerRumble = $Rumble
@onready var touch: TouchControls = $Hud/TouchControls
@onready var controls_help: ControlsHelp = $Hud/ControlsHelp
@onready var debug_lines: MovementDebugLines = $DebugLines

var _pending_spawn: bool = false
var _spawn_position: Vector3 = Vector3.ZERO
var _spawn_yaw: float = 0.0


func _ready() -> void:
	input.body = body
	body.input_provider = input.provider
	var store: UserSettings = get_node_or_null(^"/root/Settings") as UserSettings
	if store != null:
		input.use_user_settings(store)
		touch.set_touch_layout(store.touch_layout())
		store.touch_layout_changed.connect(func() -> void: touch.set_touch_layout(store.touch_layout()))
		store.controller_layout_changed.connect(controls_help.refresh)
	camera.attach(body, input)
	audio.attach(body)
	rumble.attach(body, input.settings)
	touch.set_collector(input)
	controls_help.collector = input
	controls_help.refresh()
	debug_lines.body = body
	debug_lines.collector = input


## Places the player now. Only for level setup, before the simulation runs.
func place(pos: Vector3, yaw: float) -> void:
	_spawn_position = pos
	_spawn_yaw = yaw
	_apply_spawn()


## Moves the player at the start of the next physics tick (gameplay state only
## changes in ticks).
func request_respawn(pos: Vector3, yaw: float) -> void:
	_spawn_position = pos
	_spawn_yaw = yaw
	_pending_spawn = true


func _physics_process(_delta: float) -> void:
	if _pending_spawn:
		_pending_spawn = false
		_apply_spawn()


func _apply_spawn() -> void:
	var weapon_class: StringName = body.state.weapon_class
	body.teleport(_spawn_position, _spawn_yaw)
	body.equip_weapon_class(weapon_class)
	input.set_view(_spawn_yaw, 0.0)
	camera.snap()
