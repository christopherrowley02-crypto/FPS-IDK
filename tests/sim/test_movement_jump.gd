extends TestCase
## SPEC §3 jumping: apex 1.0 m, repeated jumps lose height, 100 ms jump buffer and
## 80 ms coyote time. Ticks are 1/60 s, so a window covers every tick whose age is
## within it: 100 ms = 6 ticks; 80 ms = 4 ticks (the 5th is already 83 ms).

const FORWARD: Vector2 = Vector2(0.0, 1.0)
const JUMP: int = PlayerInput.JUMP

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


func _jumped() -> bool:
	return _w.body.state.events & MovementSim.Event.JUMPED != 0


## Jumps from the ground and returns the apex height above the take-off point.
func _jump_height(move: Vector2 = Vector2.ZERO) -> float:
	var y0: float = _w.body.global_position.y
	_w.tap(_in(move), JUMP)
	assert_true(_jumped(), "jump started")
	var apex: float = y0
	while _w.body.state.mode != MovementState.Mode.GROUND:
		_w.run(_in(move), 1)
		apex = maxf(apex, _w.body.global_position.y)
		if _w.ticks_run > 100000:
			break
	return apex - y0


func test_jump_apex_is_one_metre() -> void:
	await wait_physics_ticks(1)
	_w.settle()
	assert_near(_jump_height(), 1.0, 0.01, "standing jump apex")
	_w.run(_in(Vector2.ZERO), 60)
	_w.run(_in(FORWARD, PlayerInput.SPRINT), 30)
	assert_near(_jump_height(FORWARD), 1.0, 0.01, "running jump apex")


func test_landing_reports_impact_speed() -> void:
	await wait_physics_ticks(1)
	_w.settle()
	var impacts: Array[float] = []
	_w.body.landed.connect(func(speed: float) -> void: impacts.append(speed))
	_jump_height()
	assert_eq(impacts.size(), 1, "one landing")
	assert_near(impacts[0], _cfg.jump_velocity(1.0), 0.4, "lands at about take-off speed")


func test_no_jump_in_mid_air() -> void:
	await wait_physics_ticks(1)
	_w.settle()
	_w.tap(_in(Vector2.ZERO), JUMP)
	_w.run(_in(Vector2.ZERO), 10)
	var vy: float = _w.body.velocity.y
	_w.tap(_in(Vector2.ZERO), JUMP)
	assert_false(_jumped(), "no second jump in the air")
	assert_true(_w.body.velocity.y < vy, "still decelerating")


func test_repeated_jumps_lose_height_then_recover() -> void:
	await wait_physics_ticks(1)
	_w.settle()
	var heights: PackedFloat32Array = []
	for i: int in 4:
		heights.append(_jump_height())
	var factors: PackedFloat32Array = _cfg.jump_chain_height_factors
	for i: int in heights.size():
		var factor: float = factors[mini(i, factors.size() - 1)]
		assert_near(heights[i], factor, 0.01, "jump %d in a row" % (i + 1))
	assert_true(heights[1] < heights[0] and heights[2] < heights[1], "each repeat is lower")
	var window_ticks: int = roundi(_cfg.jump_chain_window / _dt)
	_w.run(_in(Vector2.ZERO), window_ticks - 2)
	assert_near(_jump_height(), factors[factors.size() - 1], 0.01, "rested under the window: still low")
	_w.run(_in(Vector2.ZERO), window_ticks + 1)
	assert_near(_jump_height(), 1.0, 0.01, "rested %.1f s: full height again" % _cfg.jump_chain_window)


func test_jump_buffer_is_100ms() -> void:
	await wait_physics_ticks(1)
	var drop_from: Vector3 = Vector3(0.0, 1.5, 0.0)
	_w.reset(drop_from)
	var landed_on: int = _w.settle()
	assert_true(landed_on > 10, "fell for a while")
	var first_ground_tick: int = landed_on + 1
	var buffer_ticks: int = roundi(0.1 / _dt)
	for early: int in [0, 1, buffer_ticks, buffer_ticks + 1]:
		_w.reset(drop_from)
		var press_tick: int = first_ground_tick - early
		var jumped_on: int = -1
		for t: int in range(1, first_ground_tick + 20):
			_w.body.simulate(_in(Vector2.ZERO, JUMP if t == press_tick else 0))
			if _jumped():
				jumped_on = t
				break
		if early <= buffer_ticks:
			assert_eq(jumped_on, first_ground_tick, "press %d ms early jumps on landing" % roundi(early * _dt * 1000))
		else:
			assert_eq(jumped_on, -1, "press %d ms early is forgotten" % roundi(early * _dt * 1000))


func test_coyote_time_is_80ms() -> void:
	# A 1 m high platform whose edge is at z = -1; walk off it towards -Z.
	_w.add_box(Vector3(0.0, 0.5, 2.0), Vector3(4.0, 1.0, 6.0))
	await wait_physics_ticks(1)
	var start: Vector3 = Vector3(0.0, 1.0, 1.0)
	_w.reset(start)
	_w.settle()
	var left_ground_on: int = _w.run_until(_in(FORWARD), func(b: PlayerBody) -> bool:
		return b.state.mode == MovementState.Mode.AIR, 120)
	assert_true(left_ground_on > 0, "walked off the edge")
	var coyote_ticks: int = floori(0.08 / _dt + 1e-6)
	assert_eq(coyote_ticks, 4)
	for late: int in [1, coyote_ticks, coyote_ticks + 1, coyote_ticks + 2]:
		_w.reset(start)
		_w.settle()
		_w.run(_in(FORWARD), left_ground_on)
		assert_eq(_w.body.state.mode, MovementState.Mode.AIR)
		_w.run(_in(FORWARD), late - 1)
		_w.tap(_in(FORWARD), JUMP)
		if late <= coyote_ticks:
			assert_true(_jumped(), "jump %d ms after leaving the ground" % roundi(late * _dt * 1000))
			assert_near(_w.body.velocity.y, _cfg.jump_velocity(1.0) - _cfg.gravity * _dt, 1e-3, "full jump")
		else:
			assert_false(_jumped(), "no jump %d ms after leaving the ground" % roundi(late * _dt * 1000))
