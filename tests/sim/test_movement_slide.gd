extends TestCase
## SPEC §3 slide: crouch while sprinting slides at once at 8.5 m/s for 0.55 s with an
## eased decay; jump or crouch cancels from 0.22 s into a stand keeping part of the
## speed; 0.6 s cooldown; chained slides launch at 100/85/70 % and recover after
## 1.5 s without sliding; slight steering; aiming does not interrupt it.

const FORWARD: Vector2 = Vector2(0.0, 1.0)
const RIGHT: Vector2 = Vector2(1.0, 0.0)
const SPRINT: int = PlayerInput.SPRINT
const CROUCH: int = PlayerInput.CROUCH
const JUMP: int = PlayerInput.JUMP
const ADS: int = PlayerInput.ADS
const SLIDE: MovementState.Mode = MovementState.Mode.SLIDE

var _w: MovementWorld
var _cfg: MovementConfig
var _dt: float


func before_each() -> void:
	_w = MovementWorld.new()
	add_child(_w)
	_w.spawn()
	_cfg = _w.body.config
	_dt = PlayerBody.tick_seconds()


func after_each() -> void:
	_w.free()


func _in(move: Vector2, buttons: int = 0) -> PlayerInput:
	return MovementWorld.input(move, buttons)


func _mode() -> MovementState.Mode:
	return _w.body.state.mode


## Sprints up to speed from a fresh state, then presses crouch: slide tick 0.
func _sprint_and_slide() -> void:
	_w.reset()
	_w.run(_in(FORWARD, SPRINT), 20)
	_w.tap(_in(FORWARD, SPRINT), CROUCH)


## Holds sprint until the slide cooldown allows another slide, then slides.
## Returns the launch speed.
func _slide_again() -> float:
	_w.run_until(_in(FORWARD, SPRINT), func(b: PlayerBody) -> bool:
		return b.state.mode != SLIDE and b.state.slide_cooldown_left <= 0.0, 120)
	_w.tap(_in(FORWARD, SPRINT), CROUCH)
	assert_eq(_mode(), SLIDE, "slide %d started" % _w.body.state.slide_chain)
	return _w.body.horizontal_speed()


## Presses `bit` on slide tick `press_tick` (sprint held throughout). Returns the slide
## tick on which the slide ended and whether it was a cancel.
func _end_of_slide_with_press(press_tick: int, bit: int) -> Dictionary:
	_sprint_and_slide()
	for t: int in range(1, 60):
		var buttons: int = SPRINT | (bit if t == press_tick else 0)
		_w.body.simulate(_in(FORWARD, buttons))
		if _mode() != SLIDE:
			return {"tick": t, "cancelled": _w.body.state.events & MovementSim.Event.SLIDE_CANCELLED != 0}
	return {"tick": -1, "cancelled": false}


func test_crouch_while_sprinting_slides_at_once_at_launch_speed() -> void:
	await wait_physics_ticks(1)
	var started: Array[int] = [0]
	_w.body.slide_started.connect(func() -> void: started[0] += 1)
	_w.run(_in(FORWARD, SPRINT), 20)
	assert_near(_w.body.horizontal_speed(), 6.4, 1e-3)
	_w.tap(_in(FORWARD, SPRINT), CROUCH)
	assert_eq(_mode(), SLIDE, "slides on the press tick")
	assert_eq(started[0], 1, "slide_started emitted once")
	assert_near(_w.body.horizontal_speed(), 8.5, 1e-3, "launch speed")
	assert_near(_w.body.collision_height(), _cfg.slide_height, 1e-6)
	assert_near(_w.body.eye_height(), _cfg.slide_eye_height, 1e-6)


func test_crouch_while_walking_crouches_instead() -> void:
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD), 20)
	_w.tap(_in(FORWARD), CROUCH)
	assert_eq(_mode(), MovementState.Mode.GROUND)
	assert_eq(_w.body.state.stance, MovementState.Stance.CROUCH)
	_w.run(_in(FORWARD), 20)
	assert_near(_w.body.horizontal_speed(), _cfg.crouch_speed, 1e-3)


func test_slide_lasts_055s_with_eased_decay() -> void:
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD, SPRINT), 20)
	_w.tap(_in(FORWARD, SPRINT), CROUCH)
	var speeds: PackedFloat32Array = [_w.body.horizontal_speed()]
	var z0: float = _w.body.global_position.z
	while _mode() == SLIDE and speeds.size() < 100:
		_w.run(_in(FORWARD), 1)
		if _mode() == SLIDE:
			speeds.append(_w.body.horizontal_speed())
	assert_near(speeds.size() * _dt, 0.55, 1e-6, "slide duration")
	var drops: PackedFloat32Array = []
	for i: int in range(1, speeds.size()):
		drops.append(speeds[i - 1] - speeds[i])
	for i: int in drops.size():
		if drops[i] <= 0.0:
			fail("speed did not fall on slide tick %d" % (i + 1))
		if i > 0 and drops[i] < drops[i - 1] - 1e-4:
			fail("decay not eased: drop shrank on slide tick %d" % (i + 1))
	assert_true(drops[0] < drops[drops.size() - 1] * 0.2, "decay starts gently")
	var halfway: float = speeds[speeds.size() / 2]
	assert_true(halfway > (8.5 + _cfg.slide_end_speed) * 0.5, "keeps speed through the first half")
	var distance: float = z0 - _w.body.global_position.z
	assert_true(distance > 6.4 * 0.55, "a slide covers more ground than sprinting (%.2f m)" % distance)
	assert_eq(_w.body.state.stance, MovementState.Stance.CROUCH, "ends crouched")
	assert_true(absf(_w.body.horizontal_speed() - speeds[speeds.size() - 1]) < 0.5, "no speed jump at the end")
	_w.run(_in(FORWARD), 10)
	assert_near(_w.body.horizontal_speed(), _cfg.crouch_speed, 1e-3, "flows into crouch speed")


func test_cancel_window_opens_at_022s() -> void:
	await wait_physics_ticks(1)
	var first_allowed: int = ceili(0.22 / _dt - 1e-6)
	assert_eq(first_allowed, 14)
	for bit: int in [CROUCH, JUMP]:
		var earliest: int = 1000
		for press_tick: int in range(1, 33):
			var result: Dictionary = _end_of_slide_with_press(press_tick, bit)
			if result["cancelled"]:
				earliest = mini(earliest, result["tick"])
				assert_true(result["tick"] * _dt >= 0.22 - 1e-6,
						"press on tick %d cancelled on tick %d" % [press_tick, result["tick"]])
		assert_eq(earliest, first_allowed, "earliest cancel (%s)" % ("crouch" if bit == CROUCH else "jump"))
	# A press 100 ms or less before the window opens is buffered into it.
	assert_eq(_end_of_slide_with_press(first_allowed - 6, CROUCH), {"tick": first_allowed, "cancelled": true})
	assert_eq(_end_of_slide_with_press(first_allowed - 7, CROUCH), {"tick": 33, "cancelled": false})


func test_crouch_cancel_stands_and_keeps_part_of_the_speed() -> void:
	await wait_physics_ticks(1)
	var ended: Array[bool] = []
	_w.body.slide_ended.connect(func(cancelled: bool) -> void: ended.append(cancelled))
	_sprint_and_slide()
	_w.run(_in(FORWARD), 15)
	var slide_speed_now: float = MovementSim.slide_speed(8.5, 16 * _dt, _cfg)
	_w.tap(_in(FORWARD), CROUCH)
	assert_eq(_mode(), MovementState.Mode.GROUND)
	assert_eq(_w.body.state.stance, MovementState.Stance.STAND)
	assert_near(_w.body.collision_height(), _cfg.stand_height, 1e-6)
	assert_near(_w.body.horizontal_speed(), slide_speed_now * _cfg.slide_cancel_speed_keep, 1e-3)
	assert_between(_cfg.slide_cancel_speed_keep, 0.5, 0.99, "partly kept")
	assert_eq(ended, [true] as Array[bool], "slide_ended(cancelled = true)")


func test_jump_cancel_jumps_from_a_stand() -> void:
	await wait_physics_ticks(1)
	_sprint_and_slide()
	_w.run(_in(FORWARD), 15)
	var slide_speed_now: float = MovementSim.slide_speed(8.5, 16 * _dt, _cfg)
	_w.tap(_in(FORWARD), JUMP)
	assert_eq(_mode(), MovementState.Mode.AIR)
	assert_true(_w.body.state.events & MovementSim.Event.JUMPED != 0, "jumped")
	assert_eq(_w.body.state.stance, MovementState.Stance.STAND)
	assert_true(_w.body.velocity.y > 0.0)
	assert_near(_w.body.horizontal_speed(), slide_speed_now * _cfg.slide_cancel_speed_keep, 0.05)


func test_cooldown_is_06s() -> void:
	await wait_physics_ticks(1)
	var cooldown_ticks: int = roundi(0.6 / _dt)
	# Press 30 ticks after the slide ends: buffered, slides exactly when the cooldown ends.
	for press_after: int in [cooldown_ticks - 6, cooldown_ticks - 7, cooldown_ticks]:
		_sprint_and_slide()
		_w.run_until(_in(FORWARD, SPRINT), func(b: PlayerBody) -> bool:
			return b.state.mode != SLIDE, 60)
		_w.run(_in(FORWARD, SPRINT), press_after - 1)
		_w.tap(_in(FORWARD, SPRINT), CROUCH)
		var slid_on: int = -1
		for t: int in range(press_after, press_after + 12):
			if _mode() == SLIDE:
				slid_on = t
				break
			_w.run(_in(FORWARD, SPRINT), 1)
		if press_after >= cooldown_ticks - 6:
			assert_eq(slid_on, cooldown_ticks, "press %d ticks after the slide" % press_after)
		else:
			assert_eq(slid_on, -1, "press %d ticks after the slide expires before the cooldown" % press_after)
			assert_eq(_w.body.state.stance, MovementState.Stance.CROUCH,
					"an expired press crouches, and stays crouched while sprint is held")
			_w.run(_in(FORWARD), 1)
			_w.run(_in(FORWARD, SPRINT), 1)
			assert_eq(_w.body.state.sprint, MovementState.Sprint.SPRINT, "sprint re-engaged stands up")


func test_chained_slides_launch_at_100_85_70_percent() -> void:
	await wait_physics_ticks(1)
	_sprint_and_slide()
	var launches: PackedFloat32Array = [_w.body.horizontal_speed()]
	for i: int in 4:
		launches.append(_slide_again())
	var expected: PackedFloat32Array = [8.5, 8.5 * 0.85, 8.5 * 0.7, 8.5 * 0.7, 8.5 * 0.7]
	for i: int in expected.size():
		assert_near(launches[i], expected[i], 1e-3, "slide %d launch" % (i + 1))


func test_chain_recovers_after_15s_without_sliding() -> void:
	await wait_physics_ticks(1)
	var reset_ticks: int = roundi(1.5 / _dt)
	for wait: int in [reset_ticks - 1, reset_ticks]:
		_sprint_and_slide()
		_slide_again()
		_w.run_until(_in(FORWARD, SPRINT), func(b: PlayerBody) -> bool:
			return b.state.mode != SLIDE, 60)
		_w.run(_in(FORWARD, SPRINT), wait - 1)
		_w.tap(_in(FORWARD, SPRINT), CROUCH)
		assert_eq(_mode(), SLIDE)
		var expected: float = 8.5 if wait >= reset_ticks else 8.5 * 0.7
		assert_near(_w.body.horizontal_speed(), expected, 1e-3, "launch %d ticks after the last slide" % wait)


func test_steering_is_slight() -> void:
	await wait_physics_ticks(1)
	_sprint_and_slide()
	var start_dir: Vector3 = _w.body.state.slide_dir
	var prev: Vector3 = start_dir
	var max_step: float = deg_to_rad(_cfg.slide_steer_rate_deg) * _dt
	while _mode() == SLIDE:
		_w.run(_in(RIGHT), 1)
		if _mode() != SLIDE:
			break
		var dir: Vector3 = _w.body.state.slide_dir
		assert_true(prev.angle_to(dir) <= max_step + 1e-5, "turn per tick within the steer rate")
		prev = dir
	var total: float = rad_to_deg(start_dir.angle_to(prev))
	assert_between(total, 10.0, 45.0, "total steering over a slide (degrees)")


func test_aiming_does_not_interrupt_a_slide() -> void:
	await wait_physics_ticks(1)
	_sprint_and_slide()
	var plain: PackedFloat32Array = _w.run(_in(FORWARD), 20)
	_sprint_and_slide()
	var aiming: PackedFloat32Array = _w.run(_in(FORWARD, ADS), 20)
	assert_eq(_mode(), SLIDE, "still sliding while aiming")
	for i: int in plain.size():
		assert_near(aiming[i], plain[i], 1e-5, "same speed on slide tick %d" % (i + 1))


func test_cannot_stand_out_of_a_slide_under_a_low_ceiling() -> void:
	# A 1.5 m gap: room to slide and crouch, not to stand.
	_w.add_box(Vector3(0.0, 1.5 + 0.5, -8.0), Vector3(6.0, 1.0, 12.0))
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD, SPRINT), 10)
	_w.tap(_in(FORWARD, SPRINT), CROUCH)
	_w.run_until(_in(FORWARD), func(b: PlayerBody) -> bool:
		return b.global_position.z < -4.0, 60)
	assert_eq(_mode(), SLIDE, "slid under the ceiling")
	_w.tap(_in(FORWARD), JUMP)
	assert_eq(_mode(), SLIDE, "no jump cancel without headroom")
	_w.run_until(_in(FORWARD), func(b: PlayerBody) -> bool: return b.state.mode != SLIDE, 60)
	assert_eq(_w.body.state.stance, MovementState.Stance.CROUCH, "ends crouched under the ceiling")
	_w.tap(_in(Vector2.ZERO), CROUCH)
	assert_eq(_w.body.state.stance, MovementState.Stance.CROUCH, "cannot stand up under it")


func test_slide_ending_under_a_gap_lower_than_crouch_height_crouches_when_clear() -> void:
	# A 1.1 m gap from z = -2 to z = -6: lower than crouch height (1.25 m).
	_w.add_box(Vector3(0.0, 1.1 + 0.5, -4.0), Vector3(6.0, 1.0, 4.0))
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD, SPRINT), 10)
	_w.tap(_in(FORWARD, SPRINT), CROUCH)
	_w.run_until(_in(Vector2.ZERO), func(b: PlayerBody) -> bool: return b.state.mode != SLIDE, 60)
	assert_true(_w.body.global_position.z < -2.4, "ended under the gap")
	assert_eq(_w.body.state.stance, MovementState.Stance.CROUCH)
	assert_true(_w.body.collision_height() < 1.1, "collider still fits the gap")
	_w.run_until(_in(FORWARD), func(b: PlayerBody) -> bool: return b.global_position.z < -7.0, 600)
	assert_true(_w.body.global_position.z < -7.0, "crawled out at crouch speed")
	assert_near(_w.body.collision_height(), _cfg.crouch_height, 1e-6, "grew back to crouch height")
