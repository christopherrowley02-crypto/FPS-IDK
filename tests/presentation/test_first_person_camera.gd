extends TestCase
## The first-person camera: FOV from data (Hor+ at 16:9), ADS zoom, FOV pushes for
## sprint / tactical sprint / slide, smoothed stance and step heights, and the
## landing dip. The camera is advanced by hand with a fixed frame time.

const FRAME: float = 1.0 / 60.0
const CameraScript: GDScript = preload("res://src/presentation/camera/first_person_camera.gd")

var _w: MovementWorld
var _cam: FirstPersonCamera
var _cfg: CameraConfig


func before_each() -> void:
	_w = MovementWorld.new()
	add_child(_w)
	_w.spawn(Vector3.ZERO, 0.0)
	_cfg = load("res://data/camera/camera.tres") as CameraConfig
	_cam = CameraScript.new() as FirstPersonCamera
	_cam.config = _cfg
	_w.add_child(_cam)
	_cam.set_process(false)
	await wait_physics_ticks(1)
	_w.settle()
	_cam.attach(_w.body, null)
	_cam.snap()


func after_each() -> void:
	_w.free()


func _frames(n: int) -> void:
	for i: int in n:
		_cam.advance(FRAME)


## Horizontal FOV of a camera whose vertical FOV is `vertical_deg`, at 16:9.
static func _horizontal_16_9(vertical_deg: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(vertical_deg) * 0.5) * 16.0 / 9.0))


func test_hip_fov_is_the_configured_horizontal_fov_at_16_9() -> void:
	await wait_physics_ticks(1)
	assert_eq(_cam.keep_aspect, Camera3D.KEEP_HEIGHT, "Hor+: wider screens see more, never less")
	assert_near(_horizontal_16_9(_cam.fov), _cfg.fov_16_9_deg, 0.01)
	assert_between(_cfg.fov_16_9_deg, 70.0, 100.0, "SPEC §9 FOV range")


func test_sits_at_eye_height_and_follows_the_view() -> void:
	await wait_physics_ticks(1)
	_w.body.state.yaw = 0.7
	_w.body.state.pitch = -0.2
	_frames(1)
	assert_near(_cam.global_position.y, _w.body.config.stand_eye_height, 0.001)
	var forward: Vector3 = -_cam.global_basis.z
	assert_near(atan2(-forward.x, -forward.z), 0.7, 0.001, "yaw")
	assert_near(asin(forward.y), -0.2, 0.001, "pitch")


func test_ads_zooms_over_the_transition_time() -> void:
	await wait_physics_ticks(1)
	var ads: PlayerInput = MovementWorld.input(Vector2.ZERO, PlayerInput.ADS)
	_w.run(ads, 1)
	var frames: int = ceili(_cfg.ads_transition_time / FRAME)
	_frames(frames - 2)
	var target: float = _cfg.vertical_fov_deg(_cfg.fov_16_9_deg * _cfg.ads_fov_scale)
	assert_true(_cam.fov > target + 0.1, "still zooming before the transition time")
	_frames(2)
	assert_near(_cam.fov, target, 0.001, "fully zoomed after %d frames" % frames)
	_w.run(MovementWorld.input(Vector2.ZERO), 1)
	_frames(frames)
	assert_near(_cam.fov, _cfg.vertical_fov_deg(_cfg.fov_16_9_deg), 0.001, "back to hip FOV")


func test_fov_pushes_while_sprinting_tactical_sprinting_and_sliding() -> void:
	await wait_physics_ticks(1)
	var sprint: PlayerInput = MovementWorld.input(Vector2(0, 1), PlayerInput.SPRINT)
	_w.run(sprint, 30)
	_frames(60)
	assert_near(_horizontal_16_9(_cam.fov), _cfg.fov_16_9_deg + _cfg.sprint_fov_add_deg, 0.05, "sprint")
	_w.tap(sprint, PlayerInput.TACTICAL_SPRINT)
	_w.run(sprint, 10)
	_frames(60)
	assert_near(_horizontal_16_9(_cam.fov), _cfg.fov_16_9_deg + _cfg.tactical_fov_add_deg, 0.05, "tactical")
	_w.tap(sprint, PlayerInput.CROUCH)
	assert_eq(_w.body.state.mode, MovementState.Mode.SLIDE)
	_frames(20)
	assert_true(_horizontal_16_9(_cam.fov) > _cfg.fov_16_9_deg + _cfg.tactical_fov_add_deg + 0.5,
			"slide pushes further")


func test_slide_drops_the_eye_quickly_and_crouch_more_gently() -> void:
	await wait_physics_ticks(1)
	var sprint: PlayerInput = MovementWorld.input(Vector2(0, 1), PlayerInput.SPRINT)
	_w.run(sprint, 30)
	_frames(30)
	_w.tap(sprint, PlayerInput.CROUCH)
	_frames(6)
	var slide_drop: float = _w.body.config.stand_eye_height - (_cam.eye_height)
	var slide_total: float = _w.body.config.stand_eye_height - _w.body.config.slide_eye_height
	assert_true(slide_drop > slide_total * 0.75, "slide dip mostly done in 0.1 s (%.2f of %.2f)" % [slide_drop, slide_total])
	assert_true(slide_drop < slide_total, "but not instant")
	_w.reset(Vector3.ZERO, 0.0)
	_w.settle()
	_cam.snap()
	_w.tap(MovementWorld.input(Vector2.ZERO), PlayerInput.CROUCH)
	assert_eq(_w.body.state.stance, MovementState.Stance.CROUCH)
	_frames(6)
	var crouch_drop: float = _w.body.config.stand_eye_height - _cam.eye_height
	var crouch_total: float = _w.body.config.stand_eye_height - _w.body.config.crouch_eye_height
	assert_true(crouch_drop / crouch_total < slide_drop / slide_total, "crouch eases in more slowly than a slide")
	_frames(60)
	assert_near(_cam.eye_height, _w.body.config.crouch_eye_height, 0.001)


func test_steps_are_smoothed_not_snapped() -> void:
	await wait_physics_ticks(1)
	_w.add_stairs(0.3, 4, 0.4, -1.0)
	var walk: PlayerInput = MovementWorld.input(Vector2(0, 1))
	var steps: Array[float] = []
	_w.body.stepped_up.connect(func(h: float) -> void: steps.append(h))
	var largest_jump: float = 0.0
	var last_y: float = _cam.global_position.y
	for i: int in 90:
		_w.run(walk, 1)
		_frames(1)
		largest_jump = maxf(largest_jump, absf(_cam.global_position.y - last_y))
		last_y = _cam.global_position.y
	assert_true(steps.size() >= 3, "climbed the stairs (%d steps)" % steps.size())
	assert_true(largest_jump < 0.3 * 0.5, "largest camera move in one frame %.3f m" % largest_jump)
	_frames(60)
	assert_near(_cam.global_position.y, _w.body.global_position.y + _w.body.config.stand_eye_height, 0.001)


func test_hard_landings_dip_and_recover_soft_ones_do_not() -> void:
	await wait_physics_ticks(1)
	# Drops under the snap distance never land; a soft landing is e.g. a jump onto a box.
	_w.body.landed.emit(_cfg.landing_min_speed - 0.5)
	assert_near(_cam.landing_offset, 0.0, 0.0001, "a soft landing does not dip")
	_w.reset(Vector3(0, 4.0, 0), 0.0)
	var impacts: Array[float] = []
	_w.body.landed.connect(func(speed: float) -> void: impacts.append(speed))
	_w.settle()
	assert_true(impacts[0] > _cfg.landing_min_speed, "fell fast enough (%.1f m/s)" % impacts[0])
	var expected: float = minf((impacts[0] - _cfg.landing_min_speed) * _cfg.landing_dip_per_speed, _cfg.landing_max_dip)
	assert_near(_cam.landing_offset, -expected, 0.0001)
	_frames(60)
	assert_near(_cam.landing_offset, 0.0, 0.001, "recovered within a second")
