class_name FirstPersonCamera
extends Camera3D
## First-person view of a PlayerBody. Follows the body's interpolated position every
## frame and takes view angles from the local input every frame (so look runs at the
## display rate), or from the body's state when no input is attached. Smooths eye
## height through stance changes and stairs, dips on landing and into a slide, and
## pushes FOV while sliding and sprinting. With weapons it zooms by the weapon's
## ads_zoom as the simulated aim comes up (snapping a touch further as the sights
## seat), shows the simulated recoil and sway offset
## (so the centre of the screen is where the next unspread shot goes) and rolls a
## little on each shot. Presentation only: it never writes sim state.

@export var config: CameraConfig

var body: PlayerBody
var view: LocalInputCollector
## Optional: the scoped weapons' zoom curve comes from the held weapon's visuals.
var view_model: ViewModel
## Current smoothed values, readable by tests and the debug overlay.
var eye_height: float = 0.0
var step_offset: float = 0.0
var landing_offset: float = 0.0
var fov_push_deg: float = 0.0
var roll_kick_deg: float = 0.0
## Current weapon zoom (1 = none) and aim offset shown (degrees, x right, y up).
var zoom: float = 1.0
var shown_offset: Vector2 = Vector2.ZERO
## Extra zoom share from the sights seating, easing back to 0.
var zoom_punch: float = 0.0

var _prev_aim: float = 0.0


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
	roll_kick_deg = 0.0
	zoom_punch = 0.0
	_prev_aim = body.combat.state.aim if body.combat != null else 0.0
	_place(1.0)


func _process(delta: float) -> void:
	if body != null:
		advance(delta)


## A shot's camera roll (degrees, signed).
func kick(roll_deg: float) -> void:
	roll_kick_deg += roll_deg


## Moves the smoothed values `delta` seconds towards their targets and places the
## camera. Called every rendered frame. `fraction` is how far the display is between
## the last two physics ticks (negative: ask the engine).
func advance(delta: float, fraction: float = -1.0) -> void:
	var rate: float = config.slide_eye_rate if body.state.mode == MovementState.Mode.SLIDE else config.stance_eye_rate
	eye_height = _approach(eye_height, body.eye_height(), rate, delta)
	step_offset = _approach(step_offset, 0.0, config.step_smooth_rate, delta)
	landing_offset = _approach(landing_offset, 0.0, config.landing_recover_rate, delta)
	fov_push_deg = _approach(fov_push_deg, _target_push(), config.fov_blend_rate, delta)
	roll_kick_deg = _approach(roll_kick_deg, 0.0, config.shot_roll_recover_rate, delta)
	zoom_punch = _approach(zoom_punch, 0.0, config.ads_zoom_punch_rate, delta)
	var f: float = fraction if fraction >= 0.0 else Engine.get_physics_interpolation_fraction()
	var aim: float = body.combat.aim_at(f) if body.combat != null and body.combat.weapon() != null else 0.0
	if aim >= ViewModel.SEATED_AIM and _prev_aim < ViewModel.SEATED_AIM and delta > 0.0:
		zoom_punch = config.ads_zoom_punch
	_prev_aim = aim
	_place(f)


func _place(fraction: float) -> void:
	var origin: Vector3 = body.get_global_transform_interpolated().origin
	var yaw: float = view.yaw if view != null else body.state.yaw
	var pitch: float = view.pitch if view != null else body.state.pitch
	var combat: PlayerCombat = body.combat
	var weapon: WeaponConfig = combat.weapon() if combat != null else null
	zoom = 1.0
	shown_offset = Vector2.ZERO
	if weapon != null:
		var aim: float = combat.aim_at(fraction)
		var visuals: WeaponVisuals = view_model.visuals() if view_model != null else null
		var weight: float = visuals.zoom_weight(aim) if visuals != null else smoothstep(0.0, 1.0, aim)
		zoom = lerpf(1.0, weapon.ads_zoom, weight)
		shown_offset = combat.offset_at(fraction)
	var eye: Vector3 = origin + Vector3.UP * (eye_height + step_offset + landing_offset)
	var angles: Vector3 = Vector3(pitch + deg_to_rad(shown_offset.y), yaw - deg_to_rad(shown_offset.x),
			deg_to_rad(roll_kick_deg))
	global_transform = Transform3D(Basis.from_euler(angles), eye)
	var hip_v: float = config.vertical_fov_deg(config.fov_16_9_deg + fov_push_deg)
	fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(hip_v) * 0.5) / (zoom * (1.0 + zoom_punch))))


func _target_push() -> float:
	if body.state.mode == MovementState.Mode.SLIDE:
		return config.slide_fov_add_deg
	match body.state.sprint:
		MovementState.Sprint.TACTICAL:
			return config.tactical_fov_add_deg
		MovementState.Sprint.SPRINT:
			return config.sprint_fov_add_deg
	return 0.0


func _on_landed(impact_speed: float) -> void:
	if impact_speed <= config.landing_min_speed:
		return
	var dip: float = minf((impact_speed - config.landing_min_speed) * config.landing_dip_per_speed,
			config.landing_max_dip)
	landing_offset = minf(landing_offset, -dip)


static func _approach(value: float, target: float, rate: float, delta: float) -> float:
	return lerpf(value, target, 1.0 - exp(-rate * delta))
