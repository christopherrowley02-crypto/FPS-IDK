class_name ViewModel
extends Node3D
## The first-person weapon, a child of the camera. Each frame it poses the held
## weapon's model from the simulated state: hip to sight alignment with the aim (on
## an arc, seating with a small settle when the sights arrive), the swap and reload,
## then procedural layers from ViewModelConfig (look sway, bob,
## strafe tilt, landing dip, sprint, tactical sprint and slide poses, wall pull and
## a recoil spring kicked by every shot). Scoped weapons hide behind the scope once
## aimed. Presentation only: it reads the simulation and never writes it.

@export var config: ViewModelConfig

## Aim at or above this counts as fully up (the simulation's aim can land a float
## rounding step short of 1).
const SEATED_AIM: float = 0.9999

var body: PlayerBody
var combat: PlayerCombat
var view: LocalInputCollector
## True while the held weapon's scope covers the screen (the model is hidden), and
## how far the scope has come in since (0..1).
var scoped: bool = false
var scope_amount: float = 0.0
## Times the sights have seated (for tests).
var settles: int = 0

var _models: Dictionary[StringName, Node3D] = {}
var _model: Node3D
var _visuals: WeaponVisuals
var _flash: MeshInstance3D
var _flash_left: float = 0.0

var _sprint: float = 0.0
var _tactical: float = 0.0
var _slide: float = 0.0
var _reload: float = 0.0
var _look_sway: Vector2 = Vector2.ZERO
var _prev_look: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0
var _bob: float = 0.0
var _tilt: float = 0.0
var _landing: float = 0.0
var _wall: float = 0.0
var _kick_pos: Vector3 = Vector3.ZERO
var _kick_pos_vel: Vector3 = Vector3.ZERO
var _kick_rot: Vector3 = Vector3.ZERO
var _kick_rot_vel: Vector3 = Vector3.ZERO
var _prev_aim: float = 0.0


func _ready() -> void:
	process_priority = 11  # after the camera has been placed this frame
	_flash = MeshInstance3D.new()
	_flash.name = "MuzzleFlash"
	_flash.mesh = EffectMeshes.flash_quad()
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	_flash.top_level = true
	add_child(_flash)


func attach(target: PlayerBody, input: LocalInputCollector) -> void:
	body = target
	view = input
	combat = body.combat
	combat.loadout_changed.connect(_build_models)
	combat.shot_fired.connect(_on_shot)
	body.landed.connect(_on_landed)
	_build_models()
	snap()


## Visuals of the weapon in hand, or null.
func visuals() -> WeaponVisuals:
	var w: WeaponConfig = combat.weapon() if combat != null else null
	return config.visuals_for(w.id) if w != null else null


## World position of the held model's muzzle (tracers start here).
func muzzle_position() -> Vector3:
	var muzzle: Node3D = _model.get_node_or_null(^"Muzzle") as Node3D if _model != null else null
	return muzzle.global_position if muzzle != null else global_position


## The held weapon's model, or null.
func model() -> Node3D:
	return _model


## Drops all motion and kick (spawn, teleport).
func snap() -> void:
	_kick_pos = Vector3.ZERO
	_kick_pos_vel = Vector3.ZERO
	_kick_rot = Vector3.ZERO
	_kick_rot_vel = Vector3.ZERO
	_look_sway = Vector2.ZERO
	_prev_look = _look()
	_landing = 0.0
	_flash_left = 0.0
	advance(0.0, 1.0)


func _process(delta: float) -> void:
	if body != null:
		advance(delta)


## Poses the model for this frame. `fraction` is how far the display is between the
## last two physics ticks (negative: ask the engine).
func advance(delta: float, fraction: float = -1.0) -> void:
	var w: WeaponConfig = combat.weapon()
	_visuals = visuals()
	_select(w)
	if _model == null:
		scoped = false
		scope_amount = 0.0
		_flash.visible = false
		return
	var aim: float = combat.aim_at(fraction if fraction >= 0.0 else Engine.get_physics_interpolation_fraction())
	if aim >= SEATED_AIM and _prev_aim < SEATED_AIM and delta > 0.0:
		_kick_pos_vel += config.ads_settle_kick
		_kick_rot_vel += config.ads_settle_kick_rotation_deg
		settles += 1
	_prev_aim = aim
	var a: float = smoothstep(0.0, 1.0, aim)
	scoped = _visuals.scoped(aim)
	scope_amount = inverse_lerp(_visuals.scope_from_aim, 1.0, aim) if scoped else 0.0
	_model.visible = not scoped
	_step_motion(delta, a)
	var hip_rot: Vector3 = _visuals.hip_rotation_deg
	var sight: Node3D = _model.get_node(^"Sight") as Node3D
	var ads_pos: Vector3 = Vector3(0.0, 0.0, -_visuals.ads_eye_distance) - sight.position
	var arc: float = sin(PI * a)
	var pos: Vector3 = _visuals.hip_position.lerp(ads_pos, a) + config.ads_arc_position * arc
	var rot: Vector3 = hip_rot.lerp(Vector3.ZERO, a) + config.ads_arc_rotation_deg * arc
	var motion: float = lerpf(1.0, config.ads_motion_scale, a)
	# Poses.
	var lowered: float = _lowered(w)
	pos += config.sprint_position * _sprint + config.tactical_position * _tactical \
			+ config.slide_position * _slide * (1.0 - a) + config.reload_position * _reload * (1.0 - a) \
			+ config.lowered_position * lowered + config.wall_pull_position * _wall
	rot += config.sprint_rotation_deg * _sprint + config.tactical_rotation_deg * _tactical \
			+ config.slide_rotation_deg * _slide * (1.0 - a) + config.reload_rotation_deg * _reload * (1.0 - a) \
			+ config.lowered_rotation_deg * lowered + config.wall_pull_rotation_deg * _wall
	# Motion layers.
	var bob_size: float = _bob * motion * lerpf(1.0, config.sprint_bob_scale, maxf(_sprint, _tactical))
	pos += Vector3(cos(_bob_phase) * config.bob_amount.x, -absf(sin(_bob_phase)) * config.bob_amount.y, 0.0) * bob_size
	pos.y += _landing
	rot += Vector3(_look_sway.y, _look_sway.x, _look_sway.x * 0.5) * motion
	rot.z += _tilt * motion
	pos += _kick_pos
	rot += _kick_rot
	_model.transform = Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos)
	_place_magazine(w)
	_flash_left -= delta
	_flash.visible = _flash_left > 0.0 and not scoped
	if _flash.visible:
		_flash.global_position = muzzle_position()


func _select(w: WeaponConfig) -> void:
	var next: Node3D = _models.get(w.id, null) as Node3D if w != null else null
	if next == _model:
		return
	if _model != null:
		_model.visible = false
	_model = next
	if _model != null:
		_model.visible = true


## One model per loadout weapon, built when the loadout changes.
func _build_models() -> void:
	var wanted: Dictionary[StringName, bool] = {}
	for w: WeaponConfig in combat.loadout:
		wanted[w.id] = true
		if _models.has(w.id):
			continue
		var v: WeaponVisuals = config.visuals_for(w.id)
		assert(v != null and v.view_scene != null, "No first-person visuals for weapon %s" % w.id)
		var m: Node3D = v.view_scene.instantiate() as Node3D
		m.visible = false
		add_child(m)
		_models[w.id] = m
	for id: StringName in _models.keys():
		if not wanted.has(id):
			if _models[id] == _model:
				_model = null
			_models[id].queue_free()
			_models.erase(id)


func _step_motion(delta: float, a: float) -> void:
	var move: MovementState = body.state
	var sprinting: bool = move.sprint == MovementState.Sprint.SPRINT
	var tactical: bool = move.sprint == MovementState.Sprint.TACTICAL
	_sprint = _approach(_sprint, 1.0 if sprinting else 0.0, config.pose_rate, delta)
	_tactical = _approach(_tactical, 1.0 if tactical else 0.0, config.pose_rate, delta)
	_slide = _approach(_slide, 1.0 if move.mode == MovementState.Mode.SLIDE else 0.0, config.pose_rate, delta)
	_reload = _approach(_reload, 1.0 if combat.state.is_reloading() else 0.0, config.pose_rate, delta)
	# Look sway: the model lags the look direction a little.
	var look: Vector2 = _look()
	var target: Vector2 = Vector2.ZERO
	if delta > 0.0:
		var rate_dps: Vector2 = Vector2(angle_difference(_prev_look.x, look.x), look.y - _prev_look.y) \
				* (180.0 / PI) / delta
		target = (rate_dps * config.look_sway_per_dps).limit_length(config.look_sway_max_deg)
	_prev_look = look
	_look_sway = _look_sway.lerp(target, 1.0 - exp(-config.look_sway_rate * delta))
	# Bob while walking on the ground.
	var speed: float = body.horizontal_speed()
	var grounded: bool = move.mode == MovementState.Mode.GROUND
	_bob_phase = fmod(_bob_phase + speed * delta * config.bob_cycles_per_metre * TAU, TAU)
	var bob_target: float = clampf(speed / config.bob_full_speed, 0.0, 1.0) if grounded else 0.0
	_bob = _approach(_bob, bob_target, config.bob_rate, delta)
	# Strafe tilt towards the side the player moves to.
	var right: Vector3 = Vector3(cos(move.yaw), 0.0, -sin(move.yaw))
	var lateral: float = clampf(body.velocity.dot(right) / config.strafe_full_speed, -1.0, 1.0)
	_tilt = _approach(_tilt, -lateral * config.strafe_tilt_deg, config.tilt_rate, delta)
	_landing = _approach(_landing, 0.0, config.landing_recover_rate, delta)
	_wall = _approach(_wall, _wall_overlap(), config.wall_rate, delta)
	_step_spring(delta)


## The kick spring, in small fixed steps so it stays stable at any frame rate.
func _step_spring(delta: float) -> void:
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 240.0)
		left -= dt
		_kick_pos_vel += (-config.spring_stiffness * _kick_pos - config.spring_damping * _kick_pos_vel) * dt
		_kick_pos += _kick_pos_vel * dt
		_kick_rot_vel += (-config.spring_stiffness * _kick_rot - config.spring_damping * _kick_rot_vel) * dt
		_kick_rot += _kick_rot_vel * dt


## 0..1: how far into a wall the weapon would reach.
func _wall_overlap() -> float:
	if config.wall_check_length <= 0.0 or not is_inside_tree():
		return 0.0
	var from: Vector3 = global_position
	var to: Vector3 = from - global_basis.z * config.wall_check_length
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, PhysicsLayers.WORLD,
			[body.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 0.0
	return 1.0 - from.distance_to(hit["position"] as Vector3) / config.wall_check_length


## 0..1: how far the weapon is lowered by a swap.
func _lowered(w: WeaponConfig) -> float:
	var s: CombatState = combat.state
	match s.swap:
		CombatState.Swap.LOWERING:
			return smoothstep(0.0, 1.0, 1.0 - s.swap_left / maxf(w.lower_time, 1e-3))
		CombatState.Swap.RAISING:
			return smoothstep(0.0, 1.0, s.swap_left / maxf(w.raise_time, 1e-3))
	return 0.0


## The magazine drops out during a reload and is back in at the magazine-in moment.
func _place_magazine(w: WeaponConfig) -> void:
	var mag: Node3D = _model.get_node_or_null(^"Magazine") as Node3D
	if mag == null:
		return
	var s: CombatState = combat.state
	var out: float = 0.0
	if s.is_reloading() and not s.mag_inserted:
		var mag_in: float = w.empty_mag_in_time if s.reload == CombatState.Reload.EMPTY else w.tactical_mag_in_time
		var p: float = s.reload_elapsed / maxf(mag_in, 1e-3)
		out = smoothstep(0.0, 0.3, p) * (1.0 - smoothstep(0.65, 1.0, p))
	mag.position = Vector3.DOWN * _visuals.magazine_drop * out
	mag.visible = out < 0.95


func _on_shot(shot: ShotResult) -> void:
	var v: WeaponVisuals = config.visuals_for(shot.weapon_id)
	if v == null:
		return
	var s: float = lerpf(1.0, v.ads_kick_scale, smoothstep(0.0, 1.0, shot.request.aim))
	_kick_pos_vel.z += v.kick_back * s
	_kick_rot_vel += Vector3(v.kick_pitch, randf_range(-v.kick_yaw, v.kick_yaw),
			randf_range(-v.kick_roll, v.kick_roll)) * s
	_flash_left = config.flash_time
	var size: float = v.flash_size * randf_range(0.8, 1.2)
	_flash.scale = Vector3(size, size, size)


func _on_landed(impact_speed: float) -> void:
	if impact_speed <= config.landing_min_speed:
		return
	var dip: float = minf((impact_speed - config.landing_min_speed) * config.landing_dip_per_speed,
			config.landing_max_dip)
	_landing = minf(_landing, -dip)


func _look() -> Vector2:
	if view != null:
		return Vector2(view.yaw, view.pitch)
	return Vector2(body.state.yaw, body.state.pitch)


static func _approach(value: float, target: float, rate: float, delta: float) -> float:
	return lerpf(value, target, 1.0 - exp(-rate * delta))
