class_name LocalInputCollector
extends Node
## The local player's input. Keyboard/mouse, controller, gyro and the touch HUD
## each fill an InputSource; once per physics tick build_command() merges them into
## one PlayerInput (taps latched so none is lost between ticks). Look is applied
## every frame, so the camera can turn at the display rate while the sim reads the
## same absolute yaw and pitch each tick.

signal suspended_changed(suspended: bool)

@export var settings: InputSettings
## Base look speeds and the sensitivity scale (project data, not saved).
@export var tuning: LookTuning
@export var layouts: Array[ControllerLayout] = []

## Absolute view angles, radians. Yaw 0 faces -Z; positive yaw turns left,
## positive pitch looks up.
var yaw: float = 0.0
var pitch: float = 0.0
## The body this input controls, read for sprint state (tactical sprint requests).
var body: PlayerBody
var keyboard_mouse: KeyboardMouseInput = KeyboardMouseInput.new()
var controller: ControllerInput = ControllerInput.new()
var gyro: GyroInput = GyroInput.new()
var touch: InputSource
var provider: LocalInputProvider
var layout_index: int = 0
## Buttons sent in the last command.
var last_buttons: int = 0
## True while a menu owns input: devices are ignored and commands are neutral.
var suspended: bool = false
## Time source in seconds; replaced by tests.
var clock: Callable = func() -> float: return Time.get_ticks_usec() / 1_000_000.0


func _init() -> void:
	provider = LocalInputProvider.new(self)


func _ready() -> void:
	assert(settings != null and tuning != null and not layouts.is_empty(),
			"LocalInputCollector needs settings, tuning and layouts")
	# Own copy: menu changes must not edit the shared data resource.
	settings = settings.duplicate() as InputSettings
	set_layout(layout_index)
	var tracker: InputDeviceTracker = get_node_or_null(^"/root/ActiveInput") as InputDeviceTracker
	if tracker != null:
		tracker.joypad_disconnected.connect(_on_joypad_disconnected)


## Uses one of this collector's own presets (standalone use and tests).
func set_layout(index: int) -> void:
	layout_index = clampi(index, 0, layouts.size() - 1)
	controller.layout = layouts[layout_index]
	controller.reset()


## The controller bindings in use.
func layout() -> ControllerLayout:
	return controller.layout


## Uses the player's saved settings and controller bindings from now on. Edits to
## them (settings menu) apply at once.
func use_user_settings(store: UserSettings) -> void:
	settings = store.input
	controller.layout = store.controller_layout
	controller.reset()
	store.controller_layout_changed.connect(controller.reset)


## Touch HUD registers its source here.
func attach_touch(source: InputSource) -> void:
	touch = source


func _unhandled_input(event: InputEvent) -> void:
	if handle_event(event):
		get_viewport().set_input_as_handled()


## Routes one event to its device. Returns true if a device used it.
func handle_event(event: InputEvent) -> bool:
	if suspended:
		return false
	var used: bool = keyboard_mouse.handle_event(event, settings, tuning, ads_scale(settings.mouse_ads),
			clock.call())
	if not used:
		used = controller.handle_event(event, settings, is_body_sprinting())
	if used:
		_apply_look()
	if event.is_action_pressed(&"release_mouse"):
		set_mouse_captured(false)
	elif event is InputEventMouseButton and event.is_pressed() and event.device != InputEvent.DEVICE_ID_EMULATION \
			and not InputDeviceTracker.is_touch_platform():
		set_mouse_captured(true)
	return used


## Hands input to a menu (true) or back to the player (false). Either way every
## device starts from nothing held, so a key held across the switch does nothing.
func set_suspended(value: bool) -> void:
	var changed: bool = value != suspended
	suspended = value
	for source: InputSource in sources():
		source.reset()
	if value:
		set_mouse_captured(false)
	if changed:
		suspended_changed.emit(value)


func set_mouse_captured(captured: bool) -> void:
	keyboard_mouse.mouse_captured = captured
	if not captured:
		keyboard_mouse.release_mouse_buttons()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	poll(delta)


## Reads continuous devices (sticks, gyro) for `delta` seconds and applies look.
func poll(delta: float) -> void:
	if suspended:
		return
	var ads: bool = is_ads()
	controller.poll(delta, settings, tuning, ads_scale(settings.stick_ads))
	gyro.poll(Input.get_gyroscope(), delta, settings, tuning, ads, ads_scale(settings.gyro_ads))
	_apply_look()


func is_ads() -> bool:
	var held: int = 0
	for source: InputSource in sources():
		held |= source.held
	return held & PlayerInput.ADS != 0


func is_body_sprinting() -> bool:
	return body != null and body.state.sprint != MovementState.Sprint.NONE


func sources() -> Array[InputSource]:
	var list: Array[InputSource] = [keyboard_mouse, controller, gyro]
	if touch != null:
		list.append(touch)
	return list


## The command for physics tick `tick`.
func build_command(tick: int) -> PlayerInput:
	_apply_look()
	var cmd: PlayerInput = PlayerInput.new()
	cmd.tick = tick
	cmd.yaw = yaw
	cmd.pitch = pitch
	if suspended:
		last_buttons = 0
		return cmd
	var buttons: int = 0
	var restart: bool = false
	var best_move: Vector2 = Vector2.ZERO
	for source: InputSource in sources():
		buttons |= source.held | source.latched
		source.latched = 0
		restart = restart or source.sprint_restart
		source.sprint_restart = false
		if source.move.length_squared() > best_move.length_squared():
			best_move = source.move
	if restart and last_buttons & PlayerInput.SPRINT:
		buttons &= ~PlayerInput.SPRINT  # one tick released, so the sim sees a new press next tick
	cmd.move = best_move.limit_length(1.0)
	cmd.buttons = buttons
	last_buttons = buttons
	return cmd


## Look multiplier for a device: 1 from the hip; while aiming, its ADS percent times
## the zoom percent for the optic in use.
func ads_scale(ads_percent: int) -> float:
	if not is_ads():
		return 1.0
	return ads_percent / 100.0 * zoom_percent() / 100.0


## The zoom setting for the weapon in hand: high for scopes (LookTuning.high_zoom_from
## and up), low for iron sights.
func zoom_percent() -> int:
	var combat: PlayerCombat = body.combat if body != null else null
	var w: WeaponConfig = combat.weapon() if combat != null else null
	if w != null and w.ads_zoom >= tuning.high_zoom_from:
		return settings.zoom_high
	return settings.zoom_low


func _apply_look() -> void:
	for source: InputSource in sources():
		yaw = wrapf(yaw + source.look.x, -PI, PI)
		var limit: float = deg_to_rad(settings.max_pitch_deg)
		pitch = clampf(pitch + source.look.y, -limit, limit)
		source.look = Vector2.ZERO


## Sets the view angles, e.g. on spawn.
func set_view(new_yaw: float, new_pitch: float) -> void:
	yaw = new_yaw
	pitch = new_pitch


func _on_joypad_disconnected(device: int) -> void:
	if device == controller.device:
		controller.disconnect_device()
