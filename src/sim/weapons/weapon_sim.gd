class_name WeaponSim
extends RefCounted
## Deterministic per-tick weapon handling (SPEC §4): fire rate, ammo, reloads, swaps,
## aiming, hip spread, ADS sway and recoil. It decides which shots fire and where they
## point relative to the view; PlayerCombat traces them. Like MovementSim it reads no
## devices, clocks or globals.
##
## Order within a tick: button edges, sprint/slide transitions (movement has already
## stepped), swap, reload, fire, then the end-of-tick updates (aim, cycle, recoil
## recovery, sway). A shot therefore uses the aim, recoil and sway that were on screen
## when it was fired: what the sight shows is where the bullet goes.

enum Event {
	FIRED = 1 << 0,
	DRY_FIRE = 1 << 1,
	RELOAD_STARTED = 1 << 2,
	MAG_IN = 1 << 3,
	RELOAD_FINISHED = 1 << 4,
	RELOAD_CANCELLED = 1 << 5,
	SWAP_STARTED = 1 << 6,
	WEAPON_CHANGED = 1 << 7,
	SWAP_FINISHED = 1 << 8,
}

const EPS: float = 1e-5


## Fills `s.slots` for `weapons` with full magazines and reserves.
static func equip(s: CombatState, weapons: Array[WeaponConfig]) -> void:
	s.slots.clear()
	for w: WeaponConfig in weapons:
		var slot: WeaponSlotState = WeaponSlotState.new()
		slot.ammo = w.mag_size
		slot.reserve = w.reserve_ammo
		s.slots.append(slot)
	s.active = 0
	s.swap = CombatState.Swap.NONE
	s.reload = CombatState.Reload.NONE
	s.aim = 0.0
	s.recoil = Vector2.ZERO
	s.burst_shots = 0


## `speed` is the body's horizontal speed (m/s), for hip-fire movement spread.
static func step(s: CombatState, input: PlayerInput, move: MovementState, speed: float,
		weapons: Array[WeaponConfig], cfg: CombatConfig, dt: float) -> void:
	s.events = 0
	s.shots.clear()
	if weapons.is_empty():
		return
	var pressed: int = input.buttons & ~s.prev_buttons
	s.prev_buttons = input.buttons
	s.reload_age = _age(s.reload_age, pressed & PlayerInput.RELOAD != 0, cfg.reload_buffer_time, dt)
	s.fire_age = _age(s.fire_age, pressed & PlayerInput.FIRE != 0, cfg.fire_buffer_time, dt)
	_track_movement(s, move, weapons[s.active])
	_step_swap(s, pressed, weapons, dt)
	_step_reload(s, input, pressed, weapons[s.active], dt)
	var fired: bool = _step_fire(s, input, pressed, move, speed, weapons[s.active], cfg)
	_end_of_tick(s, input, move, weapons[s.active], fired, dt)


static func _age(age: float, pressed_now: bool, window: float, dt: float) -> float:
	if pressed_now:
		return 0.0
	if age < 0.0:
		return -1.0
	age += dt
	return age if age <= window + EPS else -1.0


## Sprint and slide hold fire back for a moment: after a sprint ends, or from the
## start of a slide (a slide ends the sprint, and its own, shorter delay replaces the
## sprint's).
static func _track_movement(s: CombatState, move: MovementState, w: WeaponConfig) -> void:
	if move.mode == MovementState.Mode.SLIDE and s.prev_mode != MovementState.Mode.SLIDE:
		s.ready_delay = w.slide_to_fire_time
	elif move.sprint == MovementState.Sprint.NONE and s.prev_sprint != MovementState.Sprint.NONE:
		var delay: float = w.tactical_sprint_to_fire_time if s.prev_sprint == MovementState.Sprint.TACTICAL \
				else w.sprint_to_fire_time
		s.ready_delay = maxf(s.ready_delay, delay)
	s.prev_sprint = move.sprint
	s.prev_mode = move.mode


static func _step_swap(s: CombatState, pressed: int, weapons: Array[WeaponConfig], dt: float) -> void:
	if s.is_swapping():
		s.swap_left -= dt
		if s.swap == CombatState.Swap.LOWERING and s.swap_left <= EPS:
			s.active = s.swap_target
			s.swap = CombatState.Swap.RAISING
			s.swap_left += weapons[s.active].raise_time
			s.recoil = Vector2.ZERO
			s.burst_shots = 0
			s.events |= Event.WEAPON_CHANGED
		if s.swap == CombatState.Swap.RAISING and s.swap_left <= EPS:
			s.swap = CombatState.Swap.NONE
			s.swap_left = 0.0
			s.events |= Event.SWAP_FINISHED
	elif pressed & PlayerInput.SWAP and weapons.size() > 1:
		if s.is_reloading():
			s.reload = CombatState.Reload.NONE
			s.events |= Event.RELOAD_CANCELLED
		s.swap = CombatState.Swap.LOWERING
		s.swap_target = (s.active + 1) % weapons.size()
		s.swap_left = weapons[s.active].lower_time
		s.reload_age = -1.0
		s.events |= Event.SWAP_STARTED


static func _step_reload(s: CombatState, input: PlayerInput, pressed: int, w: WeaponConfig, dt: float) -> void:
	var slot: WeaponSlotState = s.slots[s.active]
	if s.is_reloading():
		s.reload_elapsed += dt
		var empty: bool = s.reload == CombatState.Reload.EMPTY
		var mag_in: float = w.empty_mag_in_time if empty else w.tactical_mag_in_time
		var total: float = w.empty_reload_time if empty else w.tactical_reload_time
		if not s.mag_inserted and s.reload_elapsed >= mag_in - EPS:
			var take: int = mini(w.mag_size - slot.ammo, slot.reserve)
			slot.ammo += take
			slot.reserve -= take
			s.mag_inserted = true
			s.events |= Event.MAG_IN
		if s.reload_elapsed >= total - EPS:
			s.reload = CombatState.Reload.NONE
			s.events |= Event.RELOAD_FINISHED
		elif s.mag_inserted:
			# Past the magazine insert, firing or aiming ends the reload at once.
			var auto_held: bool = w.fire_mode == WeaponConfig.FireMode.AUTO and input.has(PlayerInput.FIRE)
			if pressed & (PlayerInput.FIRE | PlayerInput.ADS) or auto_held or s.fire_age >= 0.0:
				s.reload = CombatState.Reload.NONE
				s.events |= Event.RELOAD_CANCELLED
		return
	if s.is_swapping() or slot.ammo >= w.mag_size or slot.reserve <= 0:
		return
	# Reload on request (buffered), or by itself once the magazine is empty.
	if s.reload_age >= 0.0 or slot.ammo == 0:
		s.reload = CombatState.Reload.EMPTY if slot.ammo == 0 else CombatState.Reload.TACTICAL
		s.reload_elapsed = 0.0
		s.mag_inserted = false
		s.reload_age = -1.0
		s.events |= Event.RELOAD_STARTED


static func _step_fire(s: CombatState, input: PlayerInput, pressed: int, move: MovementState, speed: float,
		w: WeaponConfig, cfg: CombatConfig) -> bool:
	var wants: bool = input.has(PlayerInput.FIRE) if w.fire_mode == WeaponConfig.FireMode.AUTO \
			else s.fire_age >= 0.0
	if not wants:
		return false
	var slot: WeaponSlotState = s.slots[s.active]
	var ready: bool = not s.is_swapping() and not s.is_reloading() and move.sprint == MovementState.Sprint.NONE \
			and move.mode != MovementState.Mode.MANTLE and s.ready_delay <= EPS and slot.cooldown <= EPS
	if not ready:
		return false
	if slot.ammo <= 0:
		if pressed & PlayerInput.FIRE:
			s.events |= Event.DRY_FIRE
		s.fire_age = -1.0
		return false
	slot.ammo -= 1
	slot.cooldown += w.fire_interval()
	s.fire_age = -1.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([s.seed, s.shot_count])
	var shot: ShotRequest = ShotRequest.new()
	shot.index = s.shot_count
	shot.aim = s.aim
	var cone: float = hip_spread(w, cfg, move, speed) * (1.0 - s.aim)
	var angle: float = rng.randf() * TAU
	shot.spread_offset = Vector2(cos(angle), sin(angle)) * cone * sqrt(rng.randf())
	shot.offset = aim_offset(s, cfg) + shot.spread_offset
	s.shots.append(shot)
	s.shot_count += 1
	var pattern: PackedVector2Array = w.recoil_pattern
	var kick: Vector2 = Vector2.ZERO
	if not pattern.is_empty():
		kick = pattern[mini(s.burst_shots, pattern.size() - 1)]
	kick += Vector2(rng.randf_range(-1.0, 1.0) * w.recoil_random.x, rng.randf_range(-1.0, 1.0) * w.recoil_random.y)
	s.recoil += kick * lerpf(w.hip_recoil_multiplier, 1.0, s.aim)
	s.burst_shots += 1
	s.since_shot = 0.0
	s.events |= Event.FIRED
	return true


## Hip-fire cone half angle for the current movement, degrees.
static func hip_spread(w: WeaponConfig, cfg: CombatConfig, move: MovementState, speed: float) -> float:
	var moving: float = clampf(speed / cfg.spread_full_move_speed, 0.0, 1.0) if cfg.spread_full_move_speed > 0.0 else 0.0
	var spread: float = w.hip_spread + w.hip_spread_moving * moving
	if move.mode == MovementState.Mode.AIR:
		spread += w.hip_spread_airborne
	return spread


## Where the next shot points relative to the view before spread, degrees: recoil
## plus ADS sway. The camera shows the same offset.
static func aim_offset(s: CombatState, cfg: CombatConfig) -> Vector2:
	return s.recoil + sway_offset(s, cfg)


static func sway_offset(s: CombatState, cfg: CombatConfig) -> Vector2:
	var amplitude: float = s.sway_amplitude * s.aim
	return Vector2(sin(TAU * cfg.sway_frequency_hz.x * s.sway_time),
			sin(TAU * cfg.sway_frequency_hz.y * s.sway_time)) * amplitude


static func _end_of_tick(s: CombatState, input: PlayerInput, move: MovementState, w: WeaponConfig,
		fired: bool, dt: float) -> void:
	var can_aim: bool = not s.is_swapping() and move.sprint == MovementState.Sprint.NONE \
			and move.mode != MovementState.Mode.MANTLE
	var aim_target: float = 1.0 if input.has(PlayerInput.ADS) and can_aim else 0.0
	s.aim = move_toward(s.aim, aim_target, dt / w.ads_time if w.ads_time > 0.0 else 1.0)
	var slot: WeaponSlotState = s.slots[s.active]
	if not s.is_swapping() or s.swap == CombatState.Swap.RAISING:
		# The tick the cooldown runs out keeps its remainder (at most one tick) for a
		# held or buffered trigger, so a burst fires at the weapon's rate. A remainder no
		# shot takes this tick is dropped: holding the trigger while the weapon cannot
		# fire (sprint, swap, reload) banks no time, and no shot of a burst comes early.
		if slot.cooldown > 0.0:
			var floor_value: float = -dt if input.has(PlayerInput.FIRE) or s.fire_age >= 0.0 else 0.0
			slot.cooldown = maxf(slot.cooldown - dt, floor_value)
		elif not fired:
			slot.cooldown = 0.0
	s.ready_delay = maxf(0.0, s.ready_delay - dt)
	if not fired:
		s.since_shot += dt
	else:
		s.since_shot = dt
	if s.since_shot >= w.recoil_recovery_delay - EPS:
		s.recoil = s.recoil.move_toward(Vector2.ZERO, w.recoil_recovery_rate * dt)
		if s.recoil == Vector2.ZERO:
			s.burst_shots = 0
	var sway_target: float = w.ads_sway_airborne if move.mode == MovementState.Mode.AIR else w.ads_sway
	s.sway_amplitude = move_toward(s.sway_amplitude, sway_target, w.sway_change_rate * dt)
	s.sway_time += dt
