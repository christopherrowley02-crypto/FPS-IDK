extends TestCase
## SPEC §4 weapon handling with the real simulation: fire rate, bolt action, reloads
## (tactical / empty, cancel after the magazine is in, buffered press), swaps and
## swap-cancel, sprint- and slide-to-fire, ADS accuracy, hip spread, airborne
## penalties, recoil, penetration, the muzzle check, hit zones and health.

const FIRE: int = PlayerInput.FIRE
const ADS: int = PlayerInput.ADS
const RELOAD: int = PlayerInput.RELOAD
const SWAP: int = PlayerInput.SWAP
const SPRINT: int = PlayerInput.SPRINT
const CROUCH: int = PlayerInput.CROUCH
const JUMP: int = PlayerInput.JUMP
const FORWARD: Vector2 = Vector2(0.0, 1.0)
## Far point straight ahead at eye height, past any target.
const AHEAD: Vector3 = Vector3(0, 1.62, -150)

var _w: CombatWorld
var _shots: Array[ShotResult] = []
var _shot_ticks: Array[int] = []
var _events: Array[String] = []
var _dt: float


func before_each() -> void:
	_w = CombatWorld.new()
	add_child(_w)
	_spawn([CombatWorld.MK4, CombatWorld.R700])
	_dt = PlayerBody.tick_seconds()


func after_each() -> void:
	_w.free()


func _spawn(weapons: Array[WeaponConfig]) -> void:
	_w.reset_world()
	_w.spawn_soldier(weapons)
	_shots.clear()
	_shot_ticks.clear()
	_events.clear()
	var c: PlayerCombat = _w.combat
	c.shot_fired.connect(func(shot: ShotResult) -> void:
		_shots.append(shot)
		_shot_ticks.append(c.tick))
	c.reload_started.connect(func(empty: bool) -> void: _log("reload_started %s" % ("empty" if empty else "tactical")))
	c.magazine_inserted.connect(func() -> void: _log("mag_in"))
	c.reload_ended.connect(func(cancelled: bool) -> void: _log("reload_cancelled" if cancelled else "reload_finished"))
	c.swap_started.connect(func(_to: int) -> void: _log("swap_started"))
	c.weapon_changed.connect(func(_slot: int) -> void: _log("weapon_changed"))
	c.swap_finished.connect(func() -> void: _log("swap_finished"))
	c.dry_fired.connect(func() -> void: _log("dry_fire"))


func _log(text: String) -> void:
	_events.append("%d %s" % [_w.combat.tick, text])


func _c() -> PlayerCombat:
	return _w.combat


func _s() -> CombatState:
	return _w.combat.state


func _step(buttons: int, move: Vector2 = Vector2.ZERO) -> void:
	_w.body.simulate(PlayerInput.make(move, 0.0, buttons))


func _run(buttons: int, count: int, move: Vector2 = Vector2.ZERO) -> void:
	for i: int in count:
		_step(buttons, move)


## Tick on which an event was logged, or -1.
func _tick_of(text: String) -> int:
	for e: String in _events:
		var parts: PackedStringArray = e.split(" ", false, 1)
		if parts[1] == text:
			return int(parts[0])
	return -1


func test_automatic_fire_matches_rpm() -> void:
	await wait_physics_ticks(1)
	_run(FIRE, 160)
	assert_eq(_shots.size(), 30, "one magazine")
	assert_eq(_shot_ticks[0], 1, "first shot on the tick the trigger is pulled")
	for i: int in range(1, _shot_ticks.size()):
		assert_between(_shot_ticks[i] - _shot_ticks[i - 1], 4, 5, "gap before shot %d" % i)
	var ideal: float = 29 * CombatWorld.MK4.fire_interval() / _dt
	assert_true(absf((_shot_ticks[-1] - _shot_ticks[0]) - ideal) <= 1.0,
			"29 intervals: %d ticks vs %.1f ideal" % [_shot_ticks[-1] - _shot_ticks[0], ideal])


## Counted from the first shot of a burst, shot n comes on the first tick at or after
## n fire intervals: never early (a banked remainder) and never a tick late.
func _assert_on_cadence(label: String) -> void:
	var interval: float = _c().weapon().fire_interval() / _dt
	assert_true(_shot_ticks.size() >= 5, "%s: %d shots" % [label, _shot_ticks.size()])
	for n: int in range(1, _shot_ticks.size()):
		assert_eq(_shot_ticks[n] - _shot_ticks[0], ceili(n * interval - 1e-4),
				"%s: shot %d after %.2f intervals' worth of ticks" % [label, n, n * interval])


func test_a_trigger_held_while_the_weapon_cannot_fire_banks_no_time() -> void:
	await wait_physics_ticks(1)
	_run(SPRINT, 40, FORWARD)
	_run(SPRINT | FIRE, 40, FORWARD)
	_assert_on_cadence("held through sprint-to-fire")
	_spawn([CombatWorld.MK4, CombatWorld.H5])
	_run(FIRE, 3)
	_step(RELOAD)
	_run(FIRE, 200)
	_shot_ticks = _shot_ticks.slice(3)
	_assert_on_cadence("held through a reload")
	_spawn([CombatWorld.MK4, CombatWorld.H5])
	_step(SWAP)
	_run(FIRE, 120)
	_assert_on_cadence("held through a swap")


func test_bolt_action_needs_a_fresh_press_and_cycles() -> void:
	await wait_physics_ticks(1)
	_spawn([CombatWorld.R700, CombatWorld.MK4])
	var cycle: int = roundi(CombatWorld.R700.fire_interval() / _dt)
	_run(FIRE, 40)
	assert_eq(_shots.size(), 1, "holding the trigger fires once")
	_run(0, cycle - 40 - 13)
	_step(FIRE)  # 12 ticks early: past the buffer
	_run(0, 12)
	assert_eq(_shots.size(), 1, "an early press is not kept past the buffer")
	_run(0, cycle - _c().tick - 6 + 1)
	_step(FIRE)  # 6 ticks (0.1 s) early: buffered
	_run(0, 10)
	assert_eq(_shots.size(), 2)
	assert_eq(_shot_ticks[1] - _shot_ticks[0], cycle, "bolt cycle %d ticks" % cycle)


func test_empty_reload_timing() -> void:
	await wait_physics_ticks(1)
	var w: WeaponConfig = CombatWorld.MK4
	while _shots.size() < w.mag_size:
		_step(FIRE)
	var last_shot: int = _c().tick
	_run(0, 200)
	var start: int = _tick_of("reload_started empty")
	assert_eq(start, last_shot + 1, "an empty magazine reloads by itself")
	assert_eq(_tick_of("mag_in") - start, roundi(w.empty_mag_in_time / _dt))
	assert_eq(_tick_of("reload_finished") - start, roundi(w.empty_reload_time / _dt))
	assert_eq(_c().slot().ammo, w.mag_size)
	assert_eq(_c().slot().reserve, w.reserve_ammo - w.mag_size)


func test_tactical_reload_timing_and_ammo() -> void:
	await wait_physics_ticks(1)
	var w: WeaponConfig = CombatWorld.MK4
	_s().slots[0].ammo = 20
	_step(RELOAD)
	var start: int = _tick_of("reload_started tactical")
	assert_eq(start, 1)
	_run(0, 200)
	assert_eq(_tick_of("mag_in") - start, roundi(w.tactical_mag_in_time / _dt))
	assert_eq(_tick_of("reload_finished") - start, roundi(w.tactical_reload_time / _dt))
	assert_eq(_c().slot().ammo, 30)
	assert_eq(_c().slot().reserve, w.reserve_ammo - 10)
	_step(RELOAD)
	assert_false(_s().is_reloading(), "a full magazine does not reload")


func test_reload_cancels_only_after_the_magazine_is_in() -> void:
	await wait_physics_ticks(1)
	var mag_in: int = roundi(CombatWorld.MK4.tactical_mag_in_time / _dt)
	_s().slots[0].ammo = 20
	_step(RELOAD)
	_run(0, 30)
	_step(FIRE)
	assert_true(_s().is_reloading(), "firing before the magazine is in does not cancel")
	assert_eq(_shots.size(), 0)
	_run(0, mag_in - 30)
	assert_eq(_c().slot().ammo, 30, "magazine in")
	_step(FIRE)
	assert_false(_s().is_reloading(), "firing after the magazine is in cancels")
	assert_eq(_tick_of("reload_cancelled"), _c().tick)
	assert_eq(_shots.size(), 1, "and fires on the same tick")
	assert_eq(_c().slot().ammo, 29)
	# Aiming cancels too.
	_s().slots[0].ammo = 10
	_run(0, 10)
	_step(RELOAD)
	_run(0, mag_in)
	_step(ADS)
	assert_false(_s().is_reloading(), "aiming after the magazine is in cancels")
	assert_eq(_c().slot().ammo, 30)


func test_reload_press_is_buffered() -> void:
	await wait_physics_ticks(1)
	var swap_ticks: int = roundi((CombatWorld.MK4.lower_time + CombatWorld.R700.raise_time) / _dt)
	_s().slots[1].ammo = 2
	_step(SWAP)
	_run(0, swap_ticks - 6)
	_step(RELOAD)  # 5 ticks before the swap ends
	_run(0, 10)
	assert_eq(_tick_of("swap_finished"), 1 + swap_ticks)
	assert_eq(_tick_of("reload_started tactical"), 1 + swap_ticks, "buffered reload starts as soon as it can")


func test_swap_timing_and_swap_cancel() -> void:
	await wait_physics_ticks(1)
	var lower: int = roundi(CombatWorld.MK4.lower_time / _dt)
	var raise: int = roundi(CombatWorld.R700.raise_time / _dt)
	_s().slots[0].ammo = 10
	_step(RELOAD)
	_run(0, 30)
	_step(SWAP)
	var swap_tick: int = _c().tick
	assert_eq(_tick_of("reload_cancelled"), swap_tick, "swapping cancels a reload")
	_run(FIRE, lower + raise - 2)
	_step(0)
	assert_eq(_shots.size(), 0, "no shots while swapping")
	assert_eq(_tick_of("weapon_changed") - swap_tick, lower)
	assert_eq(_c().weapon(), CombatWorld.R700)
	_step(FIRE)
	assert_eq(_tick_of("swap_finished") - swap_tick, lower + raise)
	assert_eq(_shots.size(), 1, "fires once the new weapon is up")
	assert_eq(_s().slots[0].ammo, 10, "cancelled before the magazine went in: no ammo gained")
	assert_eq(_s().slots[0].reserve, CombatWorld.MK4.reserve_ammo)


func test_bolt_cycle_survives_a_swap() -> void:
	await wait_physics_ticks(1)
	_spawn([CombatWorld.R700, CombatWorld.MK4])
	_step(FIRE)
	for i: int in 2:
		_step(SWAP)
		while _s().is_swapping():
			_step(0)
	assert_eq(_c().weapon(), CombatWorld.R700)
	assert_true(_c().tick > roundi(CombatWorld.R700.fire_interval() / _dt), "a full cycle has passed on the clock")
	assert_true(_c().slot().cooldown > 0.0, "but the bolt only cycles in hand")
	_step(FIRE)
	assert_eq(_shots.size(), 1, "swapping away and back does not skip the bolt")
	while _c().slot().cooldown > 0.0:
		_step(0)
	_step(FIRE)
	assert_eq(_shots.size(), 2, "the bolt finishes cycling in hand")


func test_sprint_to_fire() -> void:
	await wait_physics_ticks(1)
	for tactical: bool in [false, true]:
		_spawn([CombatWorld.MK4])
		_run(SPRINT, 40, FORWARD)
		if tactical:
			_step(SPRINT | PlayerInput.TACTICAL_SPRINT, FORWARD)
			_run(SPRINT, 5, FORWARD)
			assert_eq(_w.body.state.sprint, MovementState.Sprint.TACTICAL)
		else:
			assert_eq(_w.body.state.sprint, MovementState.Sprint.SPRINT)
		_step(SPRINT | FIRE, FORWARD)
		assert_eq(_w.body.state.sprint, MovementState.Sprint.NONE, "the trigger ends the sprint")
		var stop: int = _c().tick
		_run(SPRINT | FIRE, 40, FORWARD)
		var w: WeaponConfig = CombatWorld.MK4
		var delay: float = w.tactical_sprint_to_fire_time if tactical else w.sprint_to_fire_time
		assert_eq(_shot_ticks[0] - stop, ceili(delay / _dt - 1e-4),
				"%s-to-fire %.2f s" % ["tactical sprint" if tactical else "sprint", delay])


func test_slide_to_fire() -> void:
	await wait_physics_ticks(1)
	_run(SPRINT, 40, FORWARD)
	_step(SPRINT | CROUCH, FORWARD)
	assert_eq(_w.body.state.mode, MovementState.Mode.SLIDE)
	var start: int = _c().tick
	_run(SPRINT | FIRE, 20, FORWARD)
	var delay: float = CombatWorld.MK4.slide_to_fire_time
	assert_eq(_shot_ticks[0] - start, ceili(delay / _dt - 1e-4), "slide-to-fire %.2f s" % delay)
	assert_true(delay < CombatWorld.MK4.sprint_to_fire_time, "a slide fires sooner than a sprint")


func test_ads_fire_goes_where_the_sight_points() -> void:
	await wait_physics_ticks(1)
	var target: Vector3 = Vector3(1.5, 1.3, -30)
	_w.raise_sights(target)
	assert_eq(_s().aim, 1.0)
	for i: int in 12:
		_w.body.simulate(_w.aim_input(target, ADS | FIRE))
	assert_true(_shots.size() >= 2)
	for shot: ShotResult in _shots:
		assert_eq(shot.request.spread_offset, Vector2.ZERO, "no spread when aimed")
		var wanted: Vector3 = (target - shot.origin).normalized()
		assert_true(shot.direction.angle_to(wanted) < 1e-4, "shot %d on the sight" % shot.request.index)


func test_hip_spread_and_airborne_penalty() -> void:
	await wait_physics_ticks(1)
	var w: WeaponConfig = CombatWorld.MK4
	_run(FIRE, 140)
	var largest: float = 0.0
	for shot: ShotResult in _shots:
		largest = maxf(largest, shot.request.spread_offset.length())
		assert_true(shot.request.spread_offset.length() <= w.hip_spread + 1e-4, "inside the standing cone")
	assert_true(largest > w.hip_spread * 0.7, "hip fire does spread (largest %.2f°)" % largest)
	_spawn([CombatWorld.MK4])
	_step(JUMP)
	var airborne: Array[float] = []
	for i: int in 40:
		_step(FIRE)
		if _w.body.state.mode == MovementState.Mode.AIR and _shot_ticks.size() > 0 and _shot_ticks[-1] == _c().tick:
			airborne.append(_shots[-1].request.spread_offset.length())
	assert_true(airborne.size() >= 4, "shots while airborne")
	var air_max: float = 0.0
	for spread: float in airborne:
		air_max = maxf(air_max, spread)
		assert_true(spread <= w.hip_spread + w.hip_spread_airborne + 1e-4)
	assert_true(air_max > w.hip_spread + w.hip_spread_moving, "airborne spread is much wider (%.2f°)" % air_max)


func test_airborne_ads_sway() -> void:
	await wait_physics_ticks(1)
	var w: WeaponConfig = CombatWorld.MK4
	_w.raise_sights(AHEAD)
	_run(ADS, 10)
	assert_eq(WeaponSim.sway_offset(_s(), _c().config), Vector2.ZERO, "MK4 is steady aimed on the ground")
	_step(ADS | JUMP)
	_run(ADS, 15)
	assert_eq(_w.body.state.mode, MovementState.Mode.AIR)
	assert_near(_s().sway_amplitude, w.ads_sway_airborne, 1e-4, "sway grows fast in the air")
	assert_true(WeaponSim.sway_offset(_s(), _c().config).length() > 0.0)
	_run(ADS, 90)
	assert_eq(_w.body.state.mode, MovementState.Mode.GROUND)
	assert_near(_s().sway_amplitude, w.ads_sway, 1e-4, "and settles after landing")


func test_recoil_follows_the_pattern_and_recovers() -> void:
	await wait_physics_ticks(1)
	var w: WeaponConfig = CombatWorld.MK4
	_w.raise_sights(AHEAD)
	var before: Vector2 = _s().recoil
	var kicks: Array[Vector2] = []
	while kicks.size() < 10:
		_step(ADS | FIRE)
		if _s().events & WeaponSim.Event.FIRED:
			kicks.append(_s().recoil - before)
			before = _s().recoil
	for i: int in kicks.size():
		var expected: Vector2 = w.recoil_pattern[i]
		assert_true(absf(kicks[i].x - expected.x) <= w.recoil_random.x + 1e-4 \
				and absf(kicks[i].y - expected.y) <= w.recoil_random.y + 1e-4,
				"kick %d %s vs pattern %s" % [i, kicks[i], expected])
	var climbed: Vector2 = _s().recoil
	assert_true(climbed.y > 2.0, "the view climbs")
	var delay: int = ceili(w.recoil_recovery_delay / _dt)
	_run(ADS, delay - 2)
	assert_eq(_s().recoil, climbed, "no recovery right after firing")
	_run(ADS, ceili(climbed.length() / w.recoil_recovery_rate / _dt) + 3)
	assert_eq(_s().recoil, Vector2.ZERO, "recovers once firing stops")
	assert_eq(_s().burst_shots, 0, "and the pattern starts over")


func test_recoil_randomness_is_seeded() -> void:
	await wait_physics_ticks(1)
	var runs: Array[Array] = []
	for attempt: int in 2:
		_spawn([CombatWorld.MK4])
		_s().seed = 4242
		var seq: Array[Vector2] = []
		for i: int in 40:
			_step(FIRE)
			seq.append(_s().recoil)
		runs.append(seq)
	assert_eq(runs[0], runs[1], "same seed, same shots: client prediction matches the server")


func _one_shot_damage(panels: Array[Array], distance: float = 10.0) -> float:
	_spawn([CombatWorld.MK4])
	for p: Array in panels:
		_w.add_panel(Vector3(0, 1.0, -float(p[0])), Vector3(3, 2, float(p[1])), p[2])
	var feet: Vector3 = Vector3(0, 0, -distance)
	var target: Health = _w.add_dummy(feet)
	var point: Vector3 = CombatWorld.zone_point(feet, HitZone.TORSO)
	_w.raise_sights(point)
	_w.body.simulate(_w.aim_input(point, ADS | FIRE))
	return target.config.max_health - target.current


func test_penetration_by_surface() -> void:
	await wait_physics_ticks(1)
	var cfg: CombatConfig = CombatWorld.COMBAT_CONFIG
	var base: float = CombatWorld.MK4.damage_at(10.0)
	var wood: float = cfg.surface(&"wood").damage_multiplier
	var metal: float = cfg.surface(&"sheet_metal").damage_multiplier
	assert_near(_one_shot_damage([]), base, 1e-3, "open shot")
	assert_near(_one_shot_damage([[5.0, 0.1, &"wood"]]), base * wood, 1e-3, "through 10 cm of wood")
	assert_near(_one_shot_damage([[5.0, 0.03, &"sheet_metal"]]), base * metal, 1e-3, "through sheet metal")
	assert_near(_one_shot_damage([[4.0, 0.1, &"wood"], [6.0, 0.03, &"sheet_metal"]]), base * wood * metal, 1e-3,
			"through both")
	assert_eq(_one_shot_damage([[5.0, 0.1, &"concrete"]]), 0.0, "concrete stops bullets")
	assert_eq(_one_shot_damage([[5.0, 0.1, &""]]), 0.0, "unnamed surfaces count as concrete")
	assert_eq(_one_shot_damage([[5.0, 0.5, &"wood"]]), 0.0, "too thick to pass")
	assert_eq(_one_shot_damage([[3.0, 0.05, &"wood"], [5.0, 0.05, &"wood"], [7.0, 0.05, &"wood"]]), 0.0,
			"at most %d surfaces" % cfg.max_penetrations)
	assert_true(_shots[-1].hits.size() >= 3 and _shots[-1].hits[0].passed_through and _shots[-1].hits[1].passed_through,
			"the trace reports each surface it passed")


func test_muzzle_behind_cover_is_blocked() -> void:
	await wait_physics_ticks(1)
	for aimed: bool in [false, true]:
		_spawn([CombatWorld.MK4])
		# A wall below the eye but above the hip-fire muzzle.
		var eye: float = _w.body.eye_height()
		var hip_muzzle: float = eye + CombatWorld.MK4.muzzle_offset_hip.y
		var ads_muzzle: float = eye + CombatWorld.MK4.muzzle_offset_ads.y
		var top: float = (hip_muzzle + ads_muzzle) * 0.5
		_w.add_box(Vector3(0, top * 0.5, -1.0), Vector3(4, top, 0.1))
		var feet: Vector3 = Vector3(0, 0, -15)
		var target: Health = _w.add_dummy(feet)
		var point: Vector3 = CombatWorld.zone_point(feet, HitZone.HEAD)
		if aimed:
			_w.raise_sights(point)
		_w.body.simulate(_w.aim_input(point, (ADS if aimed else 0) | FIRE))
		assert_eq(_shots.size(), 1)
		if aimed:
			assert_false(_shots[0].muzzle_blocked, "aimed, the muzzle clears the wall")
			assert_true(target.current < target.config.max_health, "and the head shot lands")
		else:
			assert_true(_shots[0].muzzle_blocked, "hip fire: the muzzle is behind the wall")
			assert_eq(target.current, target.config.max_health, "so the wall takes the shot")
			assert_near(_shots[0].end_point.z, -0.95, 0.06, "impact on the wall's face")


func test_hit_zones_and_damage_falloff() -> void:
	await wait_physics_ticks(1)
	var cases: Array[Array] = [
		[CombatWorld.MK4, 10.0, HitZone.HEAD, 42.0], [CombatWorld.MK4, 10.0, HitZone.TORSO, 28.0],
		[CombatWorld.MK4, 10.0, HitZone.LIMB, 25.2], [CombatWorld.MK4, 50.0, HitZone.TORSO, 25.0],
		[CombatWorld.H5, 10.0, HitZone.TORSO, 26.0], [CombatWorld.H5, 25.0, HitZone.TORSO, 21.0],
		[CombatWorld.R700, 60.0, HitZone.LIMB, 96.0]]
	for case: Array in cases:
		var w: WeaponConfig = case[0]
		_spawn([w])
		var feet: Vector3 = Vector3(0, 0, -float(case[1]))
		var target: Health = _w.add_dummy(feet)
		var point: Vector3 = CombatWorld.zone_point(feet, case[2])
		_w.raise_sights(point)
		_w.body.simulate(_w.aim_input(point, ADS | FIRE))
		assert_near(target.config.max_health - target.current, float(case[3]), 1e-3,
				"%s %s at %d m" % [w.id, case[2], case[1]])
		assert_eq(_shots[-1].damage[0].zone, case[2])


func test_health_does_not_regenerate_and_the_dead_stay_dead() -> void:
	await wait_physics_ticks(1)
	var feet: Vector3 = Vector3(0, 0, -10)
	var target: Health = _w.add_dummy(feet)
	var point: Vector3 = CombatWorld.zone_point(feet, HitZone.TORSO)
	_w.raise_sights(point)
	_w.body.simulate(_w.aim_input(point, ADS | FIRE))
	var after_hit: float = target.current
	_run(ADS, 300)
	assert_eq(target.current, after_hit, "no regeneration")
	var deaths: Array[int] = []
	target.died.connect(func(_info: DamageInfo) -> void: deaths.append(1))
	for i: int in 40:
		_w.body.simulate(_w.aim_input(point, ADS | FIRE))
	assert_false(target.alive)
	assert_eq(target.current, 0.0)
	assert_eq(deaths.size(), 1, "dies once")
	var hits_after: int = 0
	for shot: ShotResult in _shots.slice(4):
		hits_after += shot.damage.size()
	assert_eq(hits_after, 0, "a dead target takes no more damage")


func test_hit_zones_follow_stance() -> void:
	await wait_physics_ticks(1)
	var head: Hitbox = _c().hitboxes.boxes[0]
	assert_eq(head.zone, HitZone.HEAD)
	var standing: float = head.global_position.y
	_step(CROUCH)
	_run(0, 5)
	assert_true(head.global_position.y < standing - 0.3, "crouching lowers the head")
	assert_near(head.global_position.y, _w.body.eye_height() * standing / 1.62, 0.1)


func test_dry_fire_with_no_ammo_left() -> void:
	await wait_physics_ticks(1)
	_s().slots[0].ammo = 0
	_s().slots[0].reserve = 0
	_step(FIRE)
	assert_eq(_shots.size(), 0)
	assert_eq(_tick_of("dry_fire"), 1)
	assert_false(_s().is_reloading(), "nothing to reload")


func test_state_copy_is_deep() -> void:
	await wait_physics_ticks(1)
	_run(FIRE, 10)
	var copy: CombatState = _s().copy()
	assert_eq(copy.slots[0].ammo, _s().slots[0].ammo)
	assert_eq(copy.recoil, _s().recoil)
	_run(FIRE, 10)
	assert_ne(copy.slots[0].ammo, _s().slots[0].ammo, "the copy does not change with the original")
