class_name MovementSim
extends RefCounted
## Deterministic per-tick player movement (SPEC §3). The result depends only on the
## body's transform and velocity, the MovementState, the PlayerInput, the
## MovementConfig and the collision world. It reads no devices, clocks or globals,
## so the server, client prediction/replay and the tests all run the same code.
##
## Timing conventions (tick = 1/60 s):
## - An action that starts on tick 0 has elapsed time n*dt on tick n.
## - A buffered press made on tick p can still be used on tick q if (q-p)*dt is at
##   most the buffer time. Coyote time works the same way after leaving the ground.

enum Event {
	JUMPED = 1 << 0,
	LANDED = 1 << 1,
	SLIDE_STARTED = 1 << 2,
	SLIDE_ENDED = 1 << 3,
	SLIDE_CANCELLED = 1 << 4,
	MANTLE_STARTED = 1 << 5,
	MANTLE_ENDED = 1 << 6,
	STEPPED_UP = 1 << 7,
	STANCE_CHANGED = 1 << 8,
	TACTICAL_STARTED = 1 << 9,
	STEPPED_DOWN = 1 << 10,
}

const EPS: float = 1e-5
## Fraction of a mantle spent rising before moving onto the ledge.
const MANTLE_RISE_PORTION: float = 0.6
## Clearance kept above a ledge while moving onto it.
const MANTLE_CLEARANCE: float = 0.03
## Analog input below this magnitude counts as no input for sprint decisions.
const SPRINT_MIN_INPUT: float = 0.3
## A contact found by a downward probe holds the body up if it is no higher than
## this above the feet. Judged by position, not normal: Jolt rounds the cylinder's
## bottom rim, so a body resting on a step edge reports a tilted (≈50°) normal.
const SUPPORT_CONTACT_ZONE: float = 0.05
## How far past a riser's contact point the step-up ray measures the step's top.
const STEP_PROBE_INSET: float = 0.03
## Gap left under the feet after a step-up; the next tick's ground probe closes it.
const STEP_CLEARANCE: float = 0.004
## Measured heights carry the physics safe margin; steps and ledges within this
## much of a limit count as within it.
const HEIGHT_TOLERANCE: float = 0.01
## How far below the feet a body that was grounded looks for ground: anything
## within a step height is followed down (stairs), anything further is a drop.
const SNAP_EXTRA: float = 0.05
## A falling body this close above a supporting contact has landed.
const LANDING_PROBE: float = 0.01
## Following the ground down by more than this in one tick is a step down.
const STEP_DOWN_MIN: float = 0.05


static func step(body: PlayerBody, s: MovementState, input: PlayerInput, cfg: MovementConfig,
		dt: float) -> void:
	s.events = 0
	s.step_up_height = 0.0
	s.step_down_height = 0.0
	var pressed: int = input.buttons & ~s.prev_buttons
	s.prev_buttons = input.buttons
	s.jump_age = _age(s.jump_age, pressed & PlayerInput.JUMP != 0, cfg.input_buffer_time, dt)
	s.crouch_age = _age(s.crouch_age, pressed & PlayerInput.CROUCH != 0, cfg.input_buffer_time, dt)
	s.tactical_age = _age(s.tactical_age, pressed & PlayerInput.TACTICAL_SPRINT != 0,
			cfg.input_buffer_time, dt)
	_tick_timers(s, cfg, dt)
	s.yaw = input.yaw
	s.pitch = input.pitch
	var wish: Vector3 = wish_direction(input.move, input.yaw)

	match s.mode:
		MovementState.Mode.MANTLE:
			_step_mantle(body, s, dt)
		MovementState.Mode.SLIDE:
			_step_slide(body, s, input, cfg, dt, wish)
		_:
			_step_ground_air(body, s, input, cfg, dt, wish)


## World-space wish vector (length ≤ 1) for a move input at a view yaw.
static func wish_direction(move: Vector2, yaw: float) -> Vector3:
	var forward: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	return (right * move.x + forward * move.y).limit_length(1.0)


static func facing(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


static func _age(age: float, pressed_now: bool, window: float, dt: float) -> float:
	if pressed_now:
		return 0.0
	if age < 0.0:
		return -1.0
	age += dt
	return age if age <= window + EPS else -1.0


static func _tick_timers(s: MovementState, cfg: MovementConfig, dt: float) -> void:
	s.slide_cooldown_left = _count_down(s.slide_cooldown_left, dt)
	if s.mode != MovementState.Mode.SLIDE:
		s.time_since_slide += dt
		if s.time_since_slide >= cfg.slide_chain_reset_time - EPS:
			s.slide_chain = 0
	if s.sprint == MovementState.Sprint.TACTICAL:
		s.tactical_left -= dt
		if s.tactical_left <= EPS:
			_end_tactical(s, cfg)
	else:
		s.tactical_recharge_left = _count_down(s.tactical_recharge_left, dt)


static func _count_down(value: float, dt: float) -> float:
	var v: float = value - dt
	return 0.0 if v <= EPS else v


# --- Ground and air --------------------------------------------------------------

static func _step_ground_air(body: PlayerBody, s: MovementState, input: PlayerInput,
		cfg: MovementConfig, dt: float, wish: Vector3) -> void:
	var on_floor: bool = s.mode == MovementState.Mode.GROUND
	var ads: bool = input.has(PlayerInput.ADS)
	if not input.has(PlayerInput.SPRINT):
		s.sprint_blocked = false
	if s.stance == MovementState.Stance.CROUCH and body.collision_height() < cfg.crouch_height - EPS:
		body.set_collision_height(cfg.crouch_height)  # squeezed under something lower: grow back
	_update_sprint(body, s, input, cfg, on_floor, ads)

	# Crouch press: a slide while sprinting (held in the buffer through the slide
	# cooldown), otherwise a crouch toggle.
	if on_floor and s.crouch_age >= 0.0:
		if s.sprint != MovementState.Sprint.NONE:
			if s.slide_cooldown_left <= 0.0 and s.stance == MovementState.Stance.STAND:
				_start_slide(body, s, cfg, wish)
				_move_slide(body, s, cfg, dt)
				return
			if s.crouch_age >= cfg.input_buffer_time - EPS:
				_stop_sprint(s, cfg)
				_set_stance(body, s, cfg, MovementState.Stance.CROUCH)
				s.sprint_blocked = input.has(PlayerInput.SPRINT)
				s.crouch_age = -1.0
		else:
			var target: MovementState.Stance = MovementState.Stance.CROUCH \
					if s.stance == MovementState.Stance.STAND else MovementState.Stance.STAND
			_set_stance(body, s, cfg, target)
			if s.stance == MovementState.Stance.CROUCH:
				s.sprint_blocked = input.has(PlayerInput.SPRINT)
			s.crouch_age = -1.0

	var jumped: bool = false
	if s.jump_age >= 0.0:
		var wants_forward: bool = input.move.y > SPRINT_MIN_INPUT
		if wants_forward and _try_start_mantle(body, s, cfg):
			s.jump_age = -1.0
			_step_mantle(body, s, dt)
			return
		if on_floor and s.stance == MovementState.Stance.CROUCH:
			# Jump from a crouch stands up first (if there is headroom).
			if _set_stance(body, s, cfg, MovementState.Stance.STAND):
				s.jump_age = -1.0
		elif _can_jump(s, cfg, on_floor):
			_jump(body, s, cfg)
			jumped = true
	elif s.mode == MovementState.Mode.AIR and input.move.y > SPRINT_MIN_INPUT \
			and body.velocity.y <= 0.0 and _try_start_mantle(body, s, cfg):
		# Automatic mantle when falling against a ledge while pushing forward.
		_step_mantle(body, s, dt)
		return

	var base_speed: float = target_speed(s, cfg, ads)
	var hv: Vector3 = Vector3(body.velocity.x, 0.0, body.velocity.z)
	if on_floor and not jumped:
		hv = _accelerate_ground(hv, wish, base_speed, cfg, dt)
	else:
		hv = _accelerate_air(hv, wish, base_speed, cfg, dt)
	var vy: float = body.velocity.y
	if on_floor and not jumped:
		vy = 0.0
	body.velocity = Vector3(hv.x, vy, hv.z)
	_move(body, s, cfg, dt, on_floor and not jumped, jumped)


static func _update_sprint(body: PlayerBody, s: MovementState, input: PlayerInput,
		cfg: MovementConfig, on_floor: bool, ads: bool) -> void:
	var move_len: float = input.move.length()
	var forward_ok: bool = move_len >= SPRINT_MIN_INPUT and input.move.y > 0.0 \
			and absf(input.move.angle_to(Vector2(0.0, 1.0))) <= deg_to_rad(cfg.sprint_max_input_angle_deg) + EPS
	# Aiming or pulling the trigger ends a sprint; the weapon's sprint-to-fire time follows.
	var wants: bool = input.has(PlayerInput.SPRINT) and forward_ok and not ads \
			and not input.has(PlayerInput.FIRE) and not s.sprint_blocked
	if s.sprint != MovementState.Sprint.NONE and not wants:
		_stop_sprint(s, cfg)
	elif s.sprint == MovementState.Sprint.NONE and wants and on_floor:
		if s.stance == MovementState.Stance.STAND or _set_stance(body, s, cfg, MovementState.Stance.STAND):
			s.sprint = MovementState.Sprint.SPRINT
	if s.sprint == MovementState.Sprint.SPRINT and s.tactical_age >= 0.0 \
			and s.tactical_recharge_left <= 0.0:
		s.sprint = MovementState.Sprint.TACTICAL
		s.tactical_left = cfg.tactical_sprint_duration
		s.tactical_age = -1.0
		s.events |= Event.TACTICAL_STARTED


static func _stop_sprint(s: MovementState, cfg: MovementConfig) -> void:
	if s.sprint == MovementState.Sprint.TACTICAL:
		s.tactical_recharge_left = cfg.tactical_sprint_recharge
	s.sprint = MovementState.Sprint.NONE
	s.tactical_left = 0.0


static func _end_tactical(s: MovementState, cfg: MovementConfig) -> void:
	s.sprint = MovementState.Sprint.SPRINT
	s.tactical_left = 0.0
	s.tactical_recharge_left = cfg.tactical_sprint_recharge


## Top speed for the current stance, sprint and ADS state.
static func target_speed(s: MovementState, cfg: MovementConfig, ads: bool) -> float:
	if ads:
		var ads_speed: float = cfg.ads_speed(s.weapon_class)
		if s.stance == MovementState.Stance.CROUCH:
			return minf(ads_speed, cfg.crouch_speed)
		return ads_speed
	if s.stance == MovementState.Stance.CROUCH:
		return cfg.crouch_speed
	match s.sprint:
		MovementState.Sprint.TACTICAL:
			return cfg.tactical_sprint_speed
		MovementState.Sprint.SPRINT:
			return cfg.sprint_speed
	return cfg.walk_speed


static func _accelerate_ground(hv: Vector3, wish: Vector3, base_speed: float,
		cfg: MovementConfig, dt: float) -> Vector3:
	if wish.length_squared() < EPS:
		return hv.move_toward(Vector3.ZERO, cfg.ground_deceleration * dt)
	var wish_dir: Vector3 = wish.normalized()
	var target_mag: float = base_speed * wish.length()
	var current: float = hv.length()
	# Keep excess speed (e.g. from a slide cancel) only while still moving along it,
	# bleeding it off at overspeed_deceleration.
	if current > target_mag and current > EPS and hv.normalized().dot(wish_dir) > 0.7:
		target_mag = maxf(target_mag, current - cfg.overspeed_deceleration * dt)
	return hv.move_toward(wish_dir * target_mag, cfg.ground_acceleration * dt)


static func _accelerate_air(hv: Vector3, wish: Vector3, base_speed: float,
		cfg: MovementConfig, dt: float) -> Vector3:
	if wish.length_squared() < EPS:
		return hv
	var target_mag: float = maxf(base_speed * wish.length(), hv.length())
	return hv.move_toward(wish.normalized() * target_mag, cfg.air_acceleration * dt)


static func _can_jump(s: MovementState, cfg: MovementConfig, on_floor: bool) -> bool:
	if on_floor:
		return true
	return s.mode == MovementState.Mode.AIR and not s.jumped_since_ground \
			and s.air_time <= cfg.coyote_time + EPS


static func _jump(body: PlayerBody, s: MovementState, cfg: MovementConfig) -> void:
	if s.jump_chain > 0 and s.grounded_time > cfg.jump_chain_window + EPS:
		s.jump_chain = 0
	var factor: float = MovementConfig.chain_factor(cfg.jump_chain_height_factors, s.jump_chain)
	s.jump_chain += 1
	body.velocity.y = cfg.jump_velocity(factor)
	s.jump_age = -1.0
	s.jumped_since_ground = true
	s.mode = MovementState.Mode.AIR
	s.events |= Event.JUMPED


## Moves the body for this tick with exact constant-acceleration integration
## (half the gravity before the move, half after). On the ground it steps up stairs
## and follows the ground down them.
static func _move(body: PlayerBody, s: MovementState, cfg: MovementConfig, dt: float,
		grounded: bool, jumped: bool) -> void:
	var vy_before: float = body.velocity.y
	if not grounded:
		body.velocity.y -= cfg.gravity * dt * 0.5
	var stepped: bool = false
	if grounded:
		stepped = _try_step_up(body, s, cfg, Vector3(body.velocity.x, 0.0, body.velocity.z) * dt)
	if not stepped:
		body.move_and_slide()
	if not grounded:
		body.velocity.y -= cfg.gravity * dt * 0.5
	var on_floor: bool = stepped or body.is_on_floor()
	if not on_floor and not jumped:
		if grounded:
			var y_before: float = body.global_position.y
			on_floor = _snap_to_support(body, cfg.max_step_height + SNAP_EXTRA)
			var dropped: float = y_before - body.global_position.y
			if dropped > STEP_DOWN_MIN:
				s.step_down_height += dropped
				s.events |= Event.STEPPED_DOWN
		elif body.velocity.y <= 0.0:
			on_floor = _snap_to_support(body, LANDING_PROBE)
	_after_move(body, s, cfg, dt, vy_before, jumped, on_floor)


## Distance down to something that holds the body up (see SUPPORT_CONTACT_ZONE)
## within `max_distance`, or -1.
static func _support_below(body: PlayerBody, from: Transform3D, max_distance: float) -> float:
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	if not body.test_move(from, Vector3.DOWN * max_distance, hit):
		return -1.0
	var distance: float = maxf(0.0, -hit.get_travel().y)
	if hit.get_position().y > from.origin.y - distance + SUPPORT_CONTACT_ZONE:
		return -1.0  # touching something beside the body, not under it
	return distance


static func _snap_to_support(body: PlayerBody, max_distance: float) -> bool:
	var distance: float = _support_below(body, body.global_transform, max_distance)
	if distance < 0.0:
		return false
	body.global_position.y -= distance
	return true


static func _after_move(body: PlayerBody, s: MovementState, cfg: MovementConfig, dt: float,
		vy_before: float, jumped: bool, on_floor: bool) -> void:
	if on_floor and not jumped:
		if s.mode == MovementState.Mode.AIR:
			s.mode = MovementState.Mode.GROUND
			s.land_speed = maxf(0.0, -vy_before)
			s.grounded_time = 0.0
			s.events |= Event.LANDED
		else:
			s.grounded_time += dt
		s.air_time = 0.0
		s.jumped_since_ground = false
		s.ground_y = body.global_position.y
		if body.velocity.y < 0.0:
			body.velocity.y = 0.0
	else:
		if s.mode == MovementState.Mode.SLIDE:
			_end_slide(s, cfg, false)
			s.mode = MovementState.Mode.AIR
		elif s.mode == MovementState.Mode.GROUND:
			s.mode = MovementState.Mode.AIR
		s.air_time += dt


## If the horizontal move is blocked by a riser no taller than max_step_height,
## moves the body onto it (feet on the step's top) and returns true.
static func _try_step_up(body: PlayerBody, s: MovementState, cfg: MovementConfig,
		motion_h: Vector3) -> bool:
	if motion_h.length() < 1e-4:
		return false
	var from: Transform3D = body.global_transform
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	if not body.test_move(from, motion_h, hit):
		return false
	if hit.get_normal().y >= cos(body.floor_max_angle):
		return false  # a walkable slope, not a step
	# Measure the step's top just past the contact point. The ray starts inside
	# anything taller than a step and then reports nothing.
	var probe: Vector3 = hit.get_position() + motion_h.normalized() * STEP_PROBE_INSET
	var limit_y: float = from.origin.y + cfg.max_step_height + HEIGHT_TOLERANCE
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(probe.x, limit_y, probe.z), Vector3(probe.x, from.origin.y, probe.z),
			body.collision_mask, [body.get_rid()])
	var ray: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(query)
	if ray.is_empty() or (ray["normal"] as Vector3).y < cos(body.floor_max_angle):
		return false
	var height: float = (ray["position"] as Vector3).y - from.origin.y
	if height <= HEIGHT_TOLERANCE or height > cfg.max_step_height + HEIGHT_TOLERANCE:
		return false
	var up: Vector3 = Vector3.UP * (height + STEP_CLEARANCE)
	if body.test_move(from, up):
		return false  # no headroom
	var raised: Transform3D = from.translated(up)
	if body.test_move(raised, motion_h):
		return false  # still blocked when raised
	body.global_transform = raised.translated(motion_h)
	s.step_up_height += height
	s.events |= Event.STEPPED_UP
	return true


# --- Slide -------------------------------------------------------------------------

static func _start_slide(body: PlayerBody, s: MovementState, cfg: MovementConfig,
		wish: Vector3) -> void:
	var hv: Vector3 = Vector3(body.velocity.x, 0.0, body.velocity.z)
	var dir: Vector3 = hv.normalized() if hv.length() > 0.5 else \
			(wish.normalized() if wish.length() > EPS else facing(s.yaw))
	s.slide_launch = cfg.slide_launch_speed * MovementConfig.chain_factor(cfg.slide_chain_factors, s.slide_chain)
	s.slide_chain += 1
	s.slide_dir = dir
	s.slide_elapsed = 0.0
	s.crouch_age = -1.0
	_stop_sprint(s, cfg)
	s.mode = MovementState.Mode.SLIDE
	body.set_collision_height(cfg.slide_height)
	s.events |= Event.SLIDE_STARTED


## Slide speed after `elapsed` seconds: eased decay from launch to end speed.
static func slide_speed(launch: float, elapsed: float, cfg: MovementConfig) -> float:
	var t: float = clampf(elapsed / cfg.slide_duration, 0.0, 1.0)
	var end: float = minf(cfg.slide_end_speed, launch)
	return end + (launch - end) * (1.0 - pow(t, cfg.slide_decay_exponent))


static func _step_slide(body: PlayerBody, s: MovementState, input: PlayerInput,
		cfg: MovementConfig, dt: float, wish: Vector3) -> void:
	s.slide_elapsed += dt
	var speed: float = slide_speed(s.slide_launch, s.slide_elapsed, cfg)
	if s.slide_elapsed >= cfg.slide_cancel_window - EPS and (s.jump_age >= 0.0 or s.crouch_age >= 0.0):
		if body.can_fit_height(cfg.stand_height):
			var by_jump: bool = s.jump_age >= 0.0
			s.crouch_age = -1.0
			_end_slide(s, cfg, true)
			_set_stance(body, s, cfg, MovementState.Stance.STAND)
			var kept: Vector3 = s.slide_dir * speed * cfg.slide_cancel_speed_keep
			body.velocity = Vector3(kept.x, 0.0, kept.z)
			if by_jump:
				_jump(body, s, cfg)
			_move(body, s, cfg, dt, not by_jump, by_jump)
			return
	if s.slide_elapsed >= cfg.slide_duration - EPS:
		_end_slide(s, cfg, false)
		_set_stance(body, s, cfg, MovementState.Stance.CROUCH)
		_step_ground_air(body, s, input, cfg, dt, wish)
		return
	if wish.length_squared() > EPS:
		var max_turn: float = deg_to_rad(cfg.slide_steer_rate_deg) * dt
		var angle: float = s.slide_dir.signed_angle_to(wish.normalized(), Vector3.UP)
		s.slide_dir = s.slide_dir.rotated(Vector3.UP, clampf(angle, -max_turn, max_turn))
	_move_slide(body, s, cfg, dt)


static func _move_slide(body: PlayerBody, s: MovementState, cfg: MovementConfig, dt: float) -> void:
	var hv: Vector3 = s.slide_dir * slide_speed(s.slide_launch, s.slide_elapsed, cfg)
	body.velocity = Vector3(hv.x, 0.0, hv.z)
	_move(body, s, cfg, dt, true, false)


static func _end_slide(s: MovementState, cfg: MovementConfig, cancelled: bool) -> void:
	s.mode = MovementState.Mode.GROUND
	s.slide_cooldown_left = cfg.slide_cooldown
	s.time_since_slide = 0.0
	s.events |= Event.SLIDE_ENDED
	if cancelled:
		s.events |= Event.SLIDE_CANCELLED


# --- Stance --------------------------------------------------------------------------

## Changes stance and collision height. Standing up fails without headroom. Crouching
## always succeeds: under a gap lower than crouch height (e.g. at the end of a slide)
## the collider keeps its current height and grows once there is room.
static func _set_stance(body: PlayerBody, s: MovementState, cfg: MovementConfig,
		stance: MovementState.Stance) -> bool:
	var height: float = cfg.stand_height if stance == MovementState.Stance.STAND else cfg.crouch_height
	if not body.set_collision_height(height) and stance == MovementState.Stance.STAND:
		return false
	if s.stance != stance:
		s.stance = stance
		s.events |= Event.STANCE_CHANGED
	return true


# --- Mantle --------------------------------------------------------------------------

## Starts a mantle if a ledge between a step and mantle_max_height (measured from
## the last ground height) is directly ahead and there is room to stand on it.
static func _try_start_mantle(body: PlayerBody, s: MovementState, cfg: MovementConfig) -> bool:
	var ahead: Vector3 = facing(s.yaw)
	var from: Transform3D = body.global_transform
	var wall: KinematicCollision3D = KinematicCollision3D.new()
	if not body.test_move(from, ahead * cfg.mantle_reach, wall):
		return false
	if wall.get_normal().y >= cos(body.floor_max_angle):
		return false
	var feet_y: float = from.origin.y
	var top_limit: float = s.ground_y + cfg.mantle_max_height + HEIGHT_TOLERANCE + MANTLE_CLEARANCE
	if top_limit <= feet_y:
		return false
	var rise: Vector3 = Vector3.UP * (top_limit - feet_y)
	if body.test_move(from, rise):
		return false  # no room to climb
	var high: Transform3D = from.translated(rise)
	var onto: Vector3 = ahead * (wall.get_travel().length() + cfg.capsule_radius * 2.0 + 0.05)
	if body.test_move(high, onto):
		return false  # ledge is taller than the limit, or blocked above
	var over: Transform3D = high.translated(onto)
	var down: float = _support_below(body, over, top_limit - s.ground_y)
	if down < 0.0:
		return false
	var target: Vector3 = over.origin + Vector3.DOWN * down
	var height: float = target.y - s.ground_y
	if height <= cfg.max_step_height + HEIGHT_TOLERANCE or height > cfg.mantle_max_height + HEIGHT_TOLERANCE:
		return false
	_stop_sprint(s, cfg)
	s.mode = MovementState.Mode.MANTLE
	s.mantle_from = from.origin
	s.mantle_to = target
	s.mantle_height = height
	s.mantle_elapsed = 0.0
	s.mantle_duration = maxf(cfg.mantle_min_duration, (target.y - feet_y) * cfg.mantle_seconds_per_meter)
	body.velocity = Vector3.ZERO
	s.events |= Event.MANTLE_STARTED
	return true


static func _step_mantle(body: PlayerBody, s: MovementState, dt: float) -> void:
	s.mantle_elapsed += dt
	var p: float = clampf(s.mantle_elapsed / s.mantle_duration, 0.0, 1.0)
	var top_y: float = s.mantle_to.y + MANTLE_CLEARANCE
	var pos: Vector3
	if p < MANTLE_RISE_PORTION:
		var r: float = ease(p / MANTLE_RISE_PORTION, 0.6)
		pos = Vector3(s.mantle_from.x, lerpf(s.mantle_from.y, top_y, r), s.mantle_from.z)
	else:
		var f: float = (p - MANTLE_RISE_PORTION) / (1.0 - MANTLE_RISE_PORTION)
		pos = Vector3(lerpf(s.mantle_from.x, s.mantle_to.x, f), top_y, lerpf(s.mantle_from.z, s.mantle_to.z, f))
	if p >= 1.0 - EPS:
		pos = s.mantle_to
		s.mode = MovementState.Mode.GROUND
		s.grounded_time = 0.0
		s.air_time = 0.0
		s.jumped_since_ground = false
		s.ground_y = pos.y
		s.events |= MovementSim.Event.MANTLE_ENDED
	body.global_position = pos
	body.velocity = Vector3.ZERO
