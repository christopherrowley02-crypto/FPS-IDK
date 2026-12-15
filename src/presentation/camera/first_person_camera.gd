class_name FirstPersonCamera
extends Camera3D
## First-person view of a PlayerBody. Follows the body's interpolated position every
## frame and takes view angles from the local input every frame (so look runs at the
## display rate), or from the body's state when no input is attached. Smooths eye
## height through stance changes and stairs, dips on landing and into a slide, and
## pushes FOV while sliding and sprinting. Presentation only: it never writes sim state.

@export var config: CameraConfig

var body: PlayerBody
var view: LocalInputCollector
## Current smoothed values, readable by tests and the debug overlay.
var eye_height: float = 0.0
var step_offset: float = 0.0
var landing_offset: float = 0.0
var fov_push_deg: float = 0.0
var ads_blend: float = 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	keep_aspect = Camera3D.KEEP_HEIGHT
	process_priority = 10  # after LocalInputCollector has applied this frame's look


func attach(target: PlayerBody, input: LocalInputCollector) -> void:
	body = target
	view = input
	body.landed.connect(_on_landed)
	body.stepped_up.connect(func(height: float) -> void: step_offset = clampf(step_offset - height, -0.6, 0.6))
	body.stepped_down.connect(func(height: float) -> void: step_offset = clampf(step_offset + height, -0.6, 0.6))
	snap()


## Jumps straight to the body's current view (spawn, teleport).
func snap() -> void:
	eye_height = body.eye_height()
	step_offset = 0.0
	landing_offset = 0.0
	fov_push_deg = _target_push()
	ads_blend = 1.0 if _ads() else 0.0
	_place()


func _process(delta: float) -> void:
	if body != null:
		advance(delta)


## Moves the smoothed values `delta` seconds towards their targets and places the
## camera. Called every rendered frame.
func advance(delta: float) -> void:
	var rate: float = config.slide_eye_rate if body.state.mode == MovementState.Mode.SLIDE else config.stance_eye_rate
	eye_height = _approach(eye_height, body.eye_height(), rate, delta)
	step_offset = _approach(step_offset, 0.0, config.step_smooth_rate, delta)
	landing_offset = _approach(landing_offset, 0.0, config.landing_recover_rate, delta)
	fov_push_deg = _approach(fov_push_deg, _target_push(), config.fov_blend_rate, delta)
	var ads_step: float = delta / maxf(config.ads_transition_time, 1e-3)
	ads_blend = move_toward(ads_blend, 1.0 if _ads() else 0.0, ads_step)
	_place()


func _place() -> void:
	var origin: Vector3 = body.get_global_transform_interpolated().origin
	var yaw: float = view.yaw if view != null else body.state.yaw
	var pitch: float = view.pitch if view != null else body.state.pitch
	var eye: Vector3 = origin + Vector3.UP * (eye_height + step_offset + landing_offset)
	global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), eye)
	var hip_h: float = config.fov_16_9_deg + fov_push_deg
	var ads_h: float = config.fov_16_9_deg * config.ads_fov_scale
	fov = config.vertical_fov_deg(lerpf(hip_h, ads_h, smoothstep(0.0, 1.0, ads_blend)))


func _target_push() -> float:
	if body.state.mode == MovementState.Mode.SLIDE:
		return config.slide_fov_add_deg
	match body.state.sprint:
		MovementState.Sprint.TACTICAL:
			return config.tactical_fov_add_deg
		MovementState.Sprint.SPRINT:
			return config.sprint_fov_add_deg
	return 0.0


func _ads() -> bool:
	return view.is_ads() if view != null else body.last_input.has(PlayerInput.ADS)


func _on_landed(impact_speed: float) -> void:
	if impact_speed <= config.landing_min_speed:
		return
	var dip: float = minf((impact_speed - config.landing_min_speed) * config.landing_dip_per_speed,
			config.landing_max_dip)
	landing_offset = minf(landing_offset, -dip)


static func _approach(value: float, target: float, rate: float, delta: float) -> float:
	return lerpf(value, target, 1.0 - exp(-rate * delta))
