class_name PlayerCombat
extends Node
## A soldier's weapons, authoritative. PlayerBody steps it once per tick after movement,
## with the same PlayerInput: WeaponSim decides the shots, this node traces them from
## the eye (Hitscan) and applies damage to the Health behind any hit zone. It emits
## signals for presentation and never references it.

signal shot_fired(shot: ShotResult)
## This soldier damaged someone (one signal per damaging hit).
signal hit_confirmed(info: DamageInfo)
signal dry_fired
signal reload_started(empty: bool)
signal magazine_inserted
signal reload_ended(cancelled: bool)
signal swap_started(to_slot: int)
## The new weapon is now in hand (it still has to come up).
signal weapon_changed(slot: int)
signal swap_finished
## A new loadout was equipped (spawn, range menu).
signal loadout_changed

@export var config: CombatConfig
@export var loadout: Array[WeaponConfig] = []
## Firing range rule: spare ammo never runs out.
@export var unlimited_reserve: bool = false
## Own hit zones, kept out of this soldier's bullets.
@export var hitboxes: HumanoidHitboxes

var state: CombatState = CombatState.new()
var body: PlayerBody
var tick: int = 0
## Aim and aim offset (recoil + sway, degrees) at the end of the previous tick, so
## presentation can interpolate between ticks.
var prev_aim: float = 0.0
var prev_offset: Vector2 = Vector2.ZERO
var _pending_loadout: Array[WeaponConfig] = []


func _ready() -> void:
	assert(config != null, "PlayerCombat needs a CombatConfig")
	body = get_parent() as PlayerBody
	state.seed = get_instance_id()
	WeaponSim.equip(state, loadout)


## Equips `weapons` (full ammo) at the start of the next tick.
func request_loadout(weapons: Array[WeaponConfig]) -> void:
	_pending_loadout = weapons.duplicate()


## The loadout waiting for the next tick, or empty.
func pending_loadout() -> Array[WeaponConfig]:
	return _pending_loadout


## Equips `weapons` now. Only for setup before the simulation runs, and resets.
func equip_now(weapons: Array[WeaponConfig]) -> void:
	loadout = weapons.duplicate()
	WeaponSim.equip(state, loadout)
	prev_aim = state.aim
	prev_offset = aim_offset()
	loadout_changed.emit()


## Full magazines and reserves for every weapon; the weapon in hand stays.
func refill() -> void:
	for i: int in state.slots.size():
		state.slots[i].ammo = loadout[i].mag_size
		state.slots[i].reserve = loadout[i].reserve_ammo


func weapon() -> WeaponConfig:
	return loadout[state.active] if not loadout.is_empty() else null


func slot() -> WeaponSlotState:
	return state.slots[state.active] if not state.slots.is_empty() else null


func weapon_class() -> StringName:
	var w: WeaponConfig = weapon()
	return w.weapon_class if w != null else &""


## Where the next shot points relative to the view before spread (degrees, x right,
## y up): recoil plus ADS sway.
func aim_offset() -> Vector2:
	return WeaponSim.aim_offset(state, config)


## Aim (0 hip .. 1 aimed) and aim offset between the last two ticks, for display;
## `fraction` is Engine.get_physics_interpolation_fraction().
func aim_at(fraction: float) -> float:
	return lerpf(prev_aim, state.aim, fraction)


func offset_at(fraction: float) -> Vector2:
	return prev_offset.lerp(aim_offset(), fraction)


func eye_position() -> Vector3:
	return body.global_position + Vector3.UP * body.eye_height()


## View basis for absolute angles (yaw 0 looks along -Z, positive pitch looks up).
static func view_basis(yaw: float, pitch: float) -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ)


## Start of a tick, before movement: a requested loadout goes in now, so movement
## already uses the new weapon's class.
func begin_tick() -> void:
	if not _pending_loadout.is_empty():
		equip_now(_pending_loadout)
		_pending_loadout = []


## Advances one tick. Called by PlayerBody.simulate() after movement.
func step(input: PlayerInput, dt: float) -> void:
	tick += 1
	prev_aim = state.aim
	prev_offset = aim_offset()
	if loadout.is_empty():
		return
	var reserve_before: Array[int] = []
	if unlimited_reserve:
		for s: WeaponSlotState in state.slots:
			reserve_before.append(s.reserve)
	WeaponSim.step(state, input, body.state, body.horizontal_speed(), loadout, config, dt)
	if unlimited_reserve:
		for i: int in state.slots.size():
			state.slots[i].reserve = reserve_before[i]
	if hitboxes != null:
		hitboxes.set_height_scale(body.collision_height() / body.config.stand_height)
	for request: ShotRequest in state.shots:
		_fire(request, input)
	_emit_events(state.events)


func _fire(request: ShotRequest, input: PlayerInput) -> void:
	var w: WeaponConfig = weapon()
	var view: Basis = view_basis(input.yaw - deg_to_rad(request.offset.x), input.pitch + deg_to_rad(request.offset.y))
	var dir: Vector3 = -view.z
	var eye: Vector3 = eye_position()
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	var exclude: Array[RID] = [body.get_rid()]
	if hitboxes != null:
		exclude.append_array(hitboxes.rids())
	var shot: ShotResult = ShotResult.new()
	shot.request = request
	shot.weapon_id = w.id
	shot.origin = eye
	shot.direction = dir
	var flat_view: Basis = view_basis(input.yaw, input.pitch)
	shot.muzzle = eye + flat_view * w.muzzle_offset_hip.lerp(w.muzzle_offset_ads, request.aim)
	shot.hits = Hitscan.trace(space, eye, dir, w.max_range, exclude, config)
	var target_point: Vector3 = shot.hits[0].position if not shot.hits.is_empty() else eye + dir * w.max_range
	var block: Dictionary = Hitscan.muzzle_block(space, eye, shot.muzzle, target_point)
	if not block.is_empty():
		var wall: TraceHit = TraceHit.new()
		wall.position = block["position"]
		wall.normal = block["normal"]
		wall.distance = eye.distance_to(wall.position)
		wall.surface = Hitscan.surface_of(block["collider"], config)
		var walls: Array[TraceHit] = [wall]
		shot.hits = walls
		shot.muzzle_blocked = true
	shot.end_point = shot.hits[-1].position if not shot.hits.is_empty() else eye + dir * w.max_range
	if not shot.hits.is_empty() and shot.hits[-1].hitbox != null:
		var hit: TraceHit = shot.hits[-1]
		var info: DamageInfo = DamageInfo.new()
		info.zone = hit.hitbox.zone
		info.amount = w.damage_at(hit.distance) * w.zone_multiplier(hit.hitbox.zone) * hit.damage_multiplier
		info.weapon_id = w.id
		info.source_position = eye
		info.hit_position = hit.position
		info.distance = hit.distance
		info.penetrated = hit.penetrated
		info.tick = tick
		if hit.hitbox.health != null and hit.hitbox.health.alive:
			hit.hitbox.health.apply_damage(info)
			shot.damage.append(info)
	shot_fired.emit(shot)
	for info: DamageInfo in shot.damage:
		hit_confirmed.emit(info)


func _emit_events(events: int) -> void:
	if events & WeaponSim.Event.DRY_FIRE:
		dry_fired.emit()
	if events & WeaponSim.Event.RELOAD_STARTED:
		reload_started.emit(state.reload == CombatState.Reload.EMPTY)
	if events & WeaponSim.Event.MAG_IN:
		magazine_inserted.emit()
	if events & WeaponSim.Event.RELOAD_FINISHED:
		reload_ended.emit(false)
	if events & WeaponSim.Event.RELOAD_CANCELLED:
		reload_ended.emit(true)
	if events & WeaponSim.Event.SWAP_STARTED:
		swap_started.emit(state.swap_target)
	if events & WeaponSim.Event.WEAPON_CHANGED:
		weapon_changed.emit(state.active)
	if events & WeaponSim.Event.SWAP_FINISHED:
		swap_finished.emit()
