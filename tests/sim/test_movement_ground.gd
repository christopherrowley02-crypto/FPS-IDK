extends TestCase
## SPEC §3 ground movement, measured by stepping the real PlayerBody through
## MovementSim against Jolt collision: walk, sprint and tactical sprint speeds,
## tactical duration and recharge, ADS speeds by weapon class, acceleration and
## friction, and strafe reversal time.

const FORWARD: Vector2 = Vector2(0.0, 1.0)
const RIGHT: Vector2 = Vector2(1.0, 0.0)
const LEFT: Vector2 = Vector2(-1.0, 0.0)
const SPRINT: int = PlayerInput.SPRINT
const TACTICAL: int = PlayerInput.TACTICAL_SPRINT
const ADS: int = PlayerInput.ADS
## "High ground acceleration and friction (no floaty drift)": full speed from rest,
## and a full stop from full speed, each within this time (DECISIONS D-016).
const SNAP_LIMIT_SECONDS: float = 0.1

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


func test_walk_speed() -> void:
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD), 30)
	var z0: float = _w.body.global_position.z
	_w.run(_in(FORWARD), 60)
	assert_near(_w.body.horizontal_speed(), 4.8, 1e-3, "walk velocity")
	assert_near(z0 - _w.body.global_position.z, 4.8, 0.01, "metres covered in one second")


func test_sprint_speed() -> void:
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD, SPRINT), 30)
	var z0: float = _w.body.global_position.z
	_w.run(_in(FORWARD, SPRINT), 60)
	assert_eq(_w.body.state.sprint, MovementState.Sprint.SPRINT)
	assert_near(_w.body.horizontal_speed(), 6.4, 1e-3, "sprint velocity")
	assert_near(z0 - _w.body.global_position.z, 6.4, 0.01, "metres covered in one second")


func test_sprint_only_works_forwards() -> void:
	await wait_physics_ticks(1)
	_w.run(_in(RIGHT, SPRINT), 30)
	assert_eq(_w.body.state.sprint, MovementState.Sprint.NONE, "no sideways sprint")
	assert_near(_w.body.horizontal_speed(), 4.8, 1e-3)
	_w.reset()
	_w.run(_in(Vector2(0.0, -1.0), SPRINT), 30)
	assert_eq(_w.body.state.sprint, MovementState.Sprint.NONE, "no backwards sprint")
	_w.reset()
	_w.run(_in(Vector2(0.5, 0.8), SPRINT), 30)
	assert_eq(_w.body.state.sprint, MovementState.Sprint.SPRINT, "diagonal within %s degrees sprints" \
			% _cfg.sprint_max_input_angle_deg)


func test_tactical_sprint_speed_and_duration() -> void:
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD, SPRINT), 10)
	_w.tap(_in(FORWARD, SPRINT), TACTICAL)
	assert_eq(_w.body.state.sprint, MovementState.Sprint.TACTICAL, "starts on the request tick")
	var tactical_ticks: int = 1
	var peak: float = 0.0
	for i: int in 200:
		_w.run(_in(FORWARD, SPRINT), 1)
		if _w.body.state.sprint == MovementState.Sprint.TACTICAL:
			tactical_ticks += 1
			peak = maxf(peak, _w.body.horizontal_speed())
	assert_near(peak, 7.4, 1e-3, "tactical sprint velocity")
	assert_near(tactical_ticks * _dt, 2.0, 1e-6, "tactical sprint lasts 2.0 s")
	assert_eq(_w.body.state.sprint, MovementState.Sprint.SPRINT, "falls back to sprint")
	assert_near(_w.body.horizontal_speed(), 6.4, 1e-3)


func test_tactical_sprint_recharge_takes_four_seconds() -> void:
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD, SPRINT), 10)
	_w.tap(_in(FORWARD, SPRINT), TACTICAL)
	var ticks_to_end: int = _w.run_until(_in(FORWARD, SPRINT), func(b: PlayerBody) -> bool:
		return b.state.sprint != MovementState.Sprint.TACTICAL, 400)
	assert_eq(ticks_to_end, 120, "tactical ends 120 ticks (2.0 s) after the request tick")
	# Requests while recharging do nothing, even when buffered right up to the end.
	var recharge_ticks: int = roundi(4.0 / _dt)
	for i: int in recharge_ticks - 1:
		var buttons: int = SPRINT | (TACTICAL if i % 20 == 0 else 0)
		_w.run(_in(FORWARD, buttons), 1)
		if _w.body.state.sprint == MovementState.Sprint.TACTICAL:
			fail("tactical sprint restarted %d ticks into a %d-tick recharge" % [i + 1, recharge_ticks])
			return
	_w.tap(_in(FORWARD, SPRINT), TACTICAL)
	assert_eq(_w.body.state.sprint, MovementState.Sprint.TACTICAL, "available again after 4.0 s")


func test_tactical_sprint_ended_early_still_recharges() -> void:
	await wait_physics_ticks(1)
	_w.run(_in(FORWARD, SPRINT), 10)
	_w.tap(_in(FORWARD, SPRINT), TACTICAL)
	_w.run(_in(FORWARD, SPRINT), 30)
	_w.run(_in(Vector2.ZERO), 5)
	assert_eq(_w.body.state.sprint, MovementState.Sprint.NONE)
	assert_near(_w.body.state.tactical_recharge_left, 4.0 - 4.0 * _dt, 1e-6, "full recharge starts at the stop")


func test_ads_speed_by_weapon_class() -> void:
	await wait_physics_ticks(1)
	assert_true(_cfg.ads_speed_by_weapon_class.size() >= 5, "several weapon classes defined")
	for weapon_class: StringName in _cfg.ads_speed_by_weapon_class:
		var expected: float = _cfg.ads_speed_by_weapon_class[weapon_class]
		assert_between(expected, 2.8, 3.9, "%s ADS speed inside the SPEC range" % weapon_class)
		for move: Vector2 in [FORWARD, RIGHT]:
			_w.reset()
			_w.body.state.weapon_class = weapon_class
			_w.run(_in(move, ADS | SPRINT), 40)
			assert_near(_w.body.horizontal_speed(), expected, 1e-3, "%s ADS speed moving %s" % [weapon_class, move])
			assert_eq(_w.body.state.sprint, MovementState.Sprint.NONE, "ADS blocks sprint")


func test_ads_speed_range_matches_spec_extremes() -> void:
	await wait_physics_ticks(1)
	var speeds: Array[float] = []
	for weapon_class: StringName in _cfg.ads_speed_by_weapon_class:
		speeds.append(_cfg.ads_speed_by_weapon_class[weapon_class])
	assert_near(speeds.min(), 2.8, 1e-6, "slowest class")
	assert_near(speeds.max(), 3.9, 1e-6, "fastest class")


func test_reaches_full_speed_and_stops_without_drift() -> void:
	await wait_physics_ticks(1)
	var to_speed: int = _w.run_until(_in(FORWARD), func(b: PlayerBody) -> bool:
		return b.horizontal_speed() >= 4.8 - 1e-3, 60)
	assert_between(to_speed * _dt, _dt, SNAP_LIMIT_SECONDS + 1e-6, "rest to walk speed")
	_w.run(_in(FORWARD, SPRINT), 30)
	_w.tap(_in(FORWARD, SPRINT), TACTICAL)
	_w.run(_in(FORWARD, SPRINT), 30)
	assert_near(_w.body.horizontal_speed(), 7.4, 1e-3)
	var z0: float = _w.body.global_position.z
	var to_stop: int = _w.run_until(_in(Vector2.ZERO), func(b: PlayerBody) -> bool:
		return b.horizontal_speed() < 1e-4, 60)
	assert_between(to_stop * _dt, _dt, SNAP_LIMIT_SECONDS + 1e-6, "tactical sprint to standstill")
	assert_true(z0 - _w.body.global_position.z < 0.5, "stopping distance under 0.5 m")
	_w.run(_in(Vector2.ZERO), 30)
	assert_near(_w.body.horizontal_speed(), 0.0, 1e-6, "no drift after stopping")


func test_full_strafe_reversal_within_100ms() -> void:
	await wait_physics_ticks(1)
	var cases: Array[Dictionary] = [{"ads": 0, "class": &"ar"}, {"ads": ADS, "class": &"smg"},
			{"ads": ADS, "class": &"lmg"}]
	for c: Dictionary in cases:
		_w.reset()
		_w.body.state.weapon_class = c["class"]
		var buttons: int = c["ads"]
		_w.run(_in(LEFT, buttons), 30)
		var top: float = _w.body.horizontal_speed()
		assert_true(_w.body.velocity.x < -top + 1e-3, "moving left at full speed")
		var ticks: int = _w.run_until(_in(RIGHT, buttons), func(b: PlayerBody) -> bool:
			return b.velocity.x >= top - 1e-3, 60)
		assert_between(ticks * _dt, _dt, 0.1 + 1e-6,
				"left-to-right reversal at %.1f m/s (ADS %s)" % [top, buttons != 0])
