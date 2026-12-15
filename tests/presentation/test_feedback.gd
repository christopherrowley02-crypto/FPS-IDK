extends TestCase
## Movement feedback: controller rumble (only on a controller, only with vibration
## on, scaled by the strength setting) and the slide sound.

const RumbleScript: GDScript = preload("res://src/presentation/feedback/controller_rumble.gd")
const AudioScript: GDScript = preload("res://src/presentation/audio/movement_audio.gd")
const PAD: int = 0

var _w: MovementWorld
var _rumble: ControllerRumble
var _audio: MovementAudio
var _settings: InputSettings
var _tracker: InputDeviceTracker


func before_each() -> void:
	_tracker = get_node(^"/root/ActiveInput") as InputDeviceTracker
	_w = MovementWorld.new()
	add_child(_w)
	_w.spawn(Vector3.ZERO, 0.0)
	_settings = (load("res://data/input/input_settings.tres") as InputSettings).duplicate() as InputSettings
	_rumble = RumbleScript.new() as ControllerRumble
	_rumble.config = load("res://data/feedback/rumble.tres") as RumbleConfig
	_w.add_child(_rumble)
	_rumble.attach(_w.body, _settings)
	_audio = AudioScript.new() as MovementAudio
	_audio.slide_stream = load("res://assets/audio/placeholder/slide.wav") as AudioStream
	_audio.fade_out_time = 0.05
	_w.add_child(_audio)
	_audio.attach(_w.body)
	await wait_physics_ticks(1)
	_w.settle()


func after_each() -> void:
	Input.stop_joy_vibration(PAD)
	_use_keyboard()
	_w.free()


func _use_controller() -> void:
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.device = PAD
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	_tracker.note_event(press)


func _use_keyboard() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	_tracker.note_event(key)


func _hard_landing() -> float:
	var impacts: Array[float] = []
	_w.body.landed.connect(func(speed: float) -> void: impacts.append(speed), CONNECT_ONE_SHOT)
	_w.reset(Vector3(0, 4.0, 0), 0.0)
	_w.settle()
	return impacts[0]


func test_hard_landing_rumbles_the_pad_in_use() -> void:
	await wait_physics_ticks(1)
	_use_controller()
	var speed: float = _hard_landing()
	var expected: Vector3 = _rumble.config.landing(speed)
	assert_true(expected.y > 0.0, "a 4 m drop is a hard landing (%.1f m/s)" % speed)
	var s: float = _settings.vibration_strength
	assert_near(_rumble.last_effect.y, expected.y * s, 0.0001)
	assert_near(Input.get_joy_vibration_strength(PAD).y, expected.y * s, 0.0001, "sent to the pad")
	assert_near(Input.get_joy_vibration_duration(PAD), expected.z, 0.0001)


func test_soft_landing_does_not_rumble() -> void:
	await wait_physics_ticks(1)
	_use_controller()
	_w.reset(Vector3(0, 0.5, 0), 0.0)
	_w.settle()
	assert_eq(_rumble.last_effect, Vector3.ZERO)


func test_no_rumble_on_keyboard_or_with_vibration_off() -> void:
	await wait_physics_ticks(1)
	_hard_landing()
	assert_eq(_rumble.last_effect, Vector3.ZERO, "keyboard in use")
	_use_controller()
	_settings.vibration_enabled = false
	_hard_landing()
	assert_eq(_rumble.last_effect, Vector3.ZERO, "vibration switched off")
	assert_eq(Input.get_joy_vibration_strength(PAD), Vector2.ZERO)


func test_slide_mantle_and_tactical_sprint_rumble() -> void:
	await wait_physics_ticks(1)
	_use_controller()
	var s: float = _settings.vibration_strength
	var sprint: PlayerInput = MovementWorld.input(Vector2(0, 1), PlayerInput.SPRINT)
	_w.run(sprint, 20)
	_w.tap(sprint, PlayerInput.TACTICAL_SPRINT)
	assert_near(_rumble.last_effect.x, _rumble.config.tactical_sprint.x * s, 0.0001, "tactical sprint")
	_w.tap(sprint, PlayerInput.CROUCH)
	assert_near(_rumble.last_effect.x, _rumble.config.slide.x * s, 0.0001, "slide")
	_w.reset(Vector3.ZERO, 0.0)
	_w.add_ledge(1.0, -0.6)
	_w.settle()
	_w.tap(MovementWorld.input(Vector2(0, 1)), PlayerInput.JUMP)
	_w.run(MovementWorld.input(Vector2(0, 1)), 10)
	assert_near(_rumble.last_effect.x, _rumble.config.mantle.x * s, 0.0001, "mantle")


func test_slide_sound_plays_with_the_slide_and_fades_out_after() -> void:
	await wait_physics_ticks(1)
	var sprint: PlayerInput = MovementWorld.input(Vector2(0, 1), PlayerInput.SPRINT)
	_w.run(sprint, 20)
	assert_false(_audio.is_slide_playing())
	_w.tap(sprint, PlayerInput.CROUCH)
	assert_true(_audio.is_slide_playing(), "starts on the slide's first tick")
	var ticks: int = _w.run_until(sprint, func(b: PlayerBody) -> bool:
		return b.state.mode != MovementState.Mode.SLIDE, 120)
	assert_true(ticks > 0, "slide ended")
	assert_true(_audio.is_slide_playing(), "fading, not cut")
	await wait_frames(30)
	assert_false(_audio.is_slide_playing(), "stopped after the fade")
