extends TestCase
## SPEC §3 terrain: smooth stairs up to 0.35 m and automatic mantle up to 1.4 m.

const FORWARD: Vector2 = Vector2(0.0, 1.0)
const SPRINT: int = PlayerInput.SPRINT
const JUMP: int = PlayerInput.JUMP
const GROUND: MovementState.Mode = MovementState.Mode.GROUND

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


func test_climbs_stairs_up_to_035_without_losing_speed_or_the_ground() -> void:
	var lanes: Array[float] = [0.15, 0.25, 0.35]
	var tops: Array[float] = []
	for i: int in lanes.size():
		tops.append(_add_stairs_to(_lane(10.0 * i), lanes[i]))
	await wait_physics_ticks(1)
	for i: int in lanes.size():
		for buttons: int in [0, SPRINT]:
			# Start 4 m back so the body is at full speed before the first riser.
			_w.reset(Vector3(10.0 * i, 0.0, 3.0))
			_w.settle()
			var speed: float = 6.4 if buttons else 4.8
			_w.run(_in(FORWARD, buttons), 20)
			var label: String = "%.2f m stairs at %.1f m/s" % [lanes[i], speed]
			assert_true(_w.body.global_position.z > -0.6, label + ": not on the stairs yet")
			var steps: int = 0
			var slowest: float = 1000.0
			while _w.body.global_position.z > -4.5 and _w.ticks_run < 100000:
				var z0: float = _w.body.global_position.z
				_w.run(_in(FORWARD, buttons), 1)
				slowest = minf(slowest, (z0 - _w.body.global_position.z) / _dt)
				if _w.body.state.events & MovementSim.Event.STEPPED_UP:
					steps += 1
				if _w.body.state.mode != GROUND:
					fail(label + ": left the ground at z = %.2f" % _w.body.global_position.z)
					break
			assert_eq(steps, 4, label + ": stepped up every step")
			assert_near(_w.body.global_position.y, tops[i], 0.01, label + ": on the top step")
			assert_true(slowest >= speed * 0.97, label + ": kept pace (slowest %.2f m/s)" % slowest)


func test_climbs_and_descends_035_stairs_at_a_slow_analog_walk() -> void:
	var top: float = _add_stairs_to(_lane(0.0), 0.35)
	await wait_physics_ticks(1)
	_w.settle()
	var slow: Vector2 = FORWARD * 0.25
	var ticks: int = _w.run_until(_in(slow), func(b: PlayerBody) -> bool:
		return b.global_position.z < -4.5, 60 * 10)
	assert_true(ticks > 0, "reached the landing at a slow walk")
	assert_near(_w.body.global_position.y, top, 0.01, "on top")
	var back: PlayerInput = MovementWorld.input(slow, 0, PI)
	ticks = _w.run_until(back, func(b: PlayerBody) -> bool:
		return b.global_position.z > 0.5 or b.state.mode != GROUND, 60 * 10)
	assert_eq(_w.body.state.mode, GROUND, "stayed on the ground walking down")
	assert_near(_w.body.global_position.y, 0.0, 0.01, "back at the bottom")


func test_steps_above_035_block() -> void:
	_w.add_ledge(0.40, -1.0)
	await wait_physics_ticks(1)
	_w.settle()
	_w.run(_in(FORWARD, SPRINT), 60)
	assert_near(_w.body.global_position.y, 0.0, 0.01, "did not climb 0.40 m")
	assert_near(_w.body.global_position.z, -1.0 + _cfg.capsule_radius, 0.02, "stopped at the face")


func test_runs_down_stairs_on_the_ground() -> void:
	var top: float = _w.add_stairs(0.35, 4, 0.5, 0.0)
	await wait_physics_ticks(1)
	for buttons: int in [0, SPRINT]:
		# Start on the landing, face +Z (yaw = PI) and walk down.
		_w.reset(Vector3(0.0, top, -3.2), PI)
		_w.settle()
		for t: int in 80:
			_w.run(MovementWorld.input(FORWARD, buttons, PI), 1)
			if _w.body.state.mode != GROUND:
				fail("left the ground going down 0.35 m stairs (tick %d, sprint %s)" % [t, buttons != 0])
				break
		assert_near(_w.body.global_position.y, 0.0, 0.01, "reached the bottom")


func test_mantles_ledges_up_to_14m() -> void:
	var heights: Array[float] = [0.45, 0.6, 1.0, 1.2, 1.4]
	for i: int in heights.size():
		_add_ledge_at(10.0 * i, heights[i])
	await wait_physics_ticks(1)
	for i: int in heights.size():
		_w.reset(Vector3(10.0 * i, 0.0, 0.0))
		_w.settle()
		var mantles: Array[float] = []
		var on_mantle: Callable = func(height: float) -> void: mantles.append(height)
		_w.body.mantle_started.connect(on_mantle)
		# Walk up to the wall, then press jump while pushing forward.
		_w.run(_in(FORWARD), 30)
		_w.tap(_in(FORWARD), JUMP)
		var ticks: int = _w.run_until(_in(FORWARD), func(b: PlayerBody) -> bool:
			return b.state.mode == GROUND and b.global_position.y > 0.1, 120)
		var label: String = "%.1f m ledge" % heights[i]
		assert_eq(mantles.size(), 1, label + ": one mantle")
		if mantles.size() == 1:
			assert_near(mantles[0], heights[i], 0.01, label + ": mantle height")
		assert_near(_w.body.global_position.y, heights[i], 0.01, label + ": standing on top")
		assert_between(ticks * _dt, _dt, 0.6, label + ": mantle time")
		_w.body.mantle_started.disconnect(on_mantle)


func test_does_not_mantle_above_14m() -> void:
	_add_ledge_at(0.0, 1.42)
	_add_ledge_at(10.0, 1.5)
	await wait_physics_ticks(1)
	for i: int in 2:
		_w.reset(Vector3(10.0 * i, 0.0, 0.0))
		_w.settle()
		_w.run(_in(FORWARD), 30)
		_w.tap(_in(FORWARD), JUMP)
		assert_eq(_w.body.state.mode, MovementState.Mode.AIR, "plain jump")
		_w.run(_in(FORWARD), 90)
		assert_near(_w.body.global_position.y, 0.0, 0.01, "still below the %s m ledge" % ["1.42", "1.5"][i])


func test_mantles_automatically_when_a_jump_falls_against_a_ledge() -> void:
	_add_ledge_at(0.0, 1.3)
	await wait_physics_ticks(1)
	_w.reset(Vector3(0.0, 0.0, 2.0))
	_w.settle()
	# Jump 2 m out: the rising part hits the wall, the mantle starts on the way down.
	_w.run(_in(FORWARD, SPRINT), 4)
	_w.tap(_in(FORWARD, SPRINT), JUMP)
	var ticks: int = _w.run_until(_in(FORWARD, SPRINT), func(b: PlayerBody) -> bool:
		return b.state.mode == MovementState.Mode.MANTLE, 90)
	assert_true(ticks > 0, "mantle started without a second press")
	_w.run_until(_in(FORWARD, SPRINT), func(b: PlayerBody) -> bool: return b.state.mode == GROUND, 60)
	assert_near(_w.body.global_position.y, 1.3, 0.01, "on top")


func test_does_not_mantle_without_pushing_forward() -> void:
	_add_ledge_at(0.0, 1.2)
	await wait_physics_ticks(1)
	_w.settle()
	_w.run(_in(FORWARD), 30)
	_w.tap(_in(Vector2.ZERO), JUMP)
	_w.run(_in(Vector2.ZERO), 90)
	assert_near(_w.body.global_position.y, 0.0, 0.01, "jumped in place, no mantle")


func _lane(x: float) -> Node3D:
	var lane: Node3D = Node3D.new()
	lane.position = Vector3(x, 0.0, 0.0)
	_w.add_child(lane)
	return lane


## A ledge 1 m ahead of x = `x`, z = 0, `height` tall.
func _add_ledge_at(x: float, height: float) -> void:
	var sb: StaticBody3D = _w.add_ledge(height, -1.0, 4.0, 4.0)
	sb.reparent(_lane(x), false)


## Four steps of `height` starting 1 m ahead, under `lane`. Returns the top height.
func _add_stairs_to(lane: Node3D, height: float) -> float:
	var before: int = _w.get_child_count()
	var top: float = _w.add_stairs(height, 4, 0.5, -1.0)
	var added: Array[Node] = _w.get_children().slice(before)
	for node: Node in added:
		node.reparent(lane, false)
	return top
