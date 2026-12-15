class_name PlayerBody
extends CharacterBody3D
## Server-authoritative player body. Each physics tick it takes one PlayerInput from
## its InputProvider, advances MovementSim, then its weapons (a PlayerCombat child
## named "Combat", if it has one) with the same input. It never reads devices or
## touches the camera; presentation nodes listen to its signals and read its state.

signal jumped
signal landed(impact_speed: float)
signal slide_started
signal slide_ended(cancelled: bool)
signal mantle_started(height: float)
signal stepped_up(height: float)
signal stepped_down(height: float)
signal stance_changed(stance: MovementState.Stance)
signal tactical_sprint_started

@export var config: MovementConfig

var state: MovementState = MovementState.new()
var input_provider: InputProvider
## When false, _physics_process does nothing and the owner calls simulate()
## directly: tests, and (later) client-side replay after a server correction.
var auto_simulate: bool = true
var last_input: PlayerInput = PlayerInput.new()

## The weapons, if this body carries any. Their class sets the ADS move speed.
var combat: PlayerCombat
## Hit points, if this body has them (a "Health" child). A dead body takes no input.
var health: Health

var _tick: int = 0
var _shape: CylinderShape3D
@onready var _collider: CollisionShape3D = $Collider


func _ready() -> void:
	assert(config != null, "PlayerBody needs a MovementConfig")
	# Each body needs its own shape: heights change per stance.
	_shape = (_collider.shape as CylinderShape3D).duplicate() as CylinderShape3D
	_shape.radius = config.capsule_radius
	_collider.shape = _shape
	_apply_height(config.stand_height)
	# Snap down onto stairs as far as we step up them.
	floor_snap_length = config.max_step_height + 0.05
	state.ground_y = global_position.y
	state.yaw = rotation.y
	combat = get_node_or_null(^"Combat") as PlayerCombat
	health = get_node_or_null(^"Health") as Health


func _physics_process(_delta: float) -> void:
	if not auto_simulate or input_provider == null:
		return
	var input: PlayerInput = input_provider.input_for_tick(_tick)
	_tick += 1
	simulate(input)


## Advances one tick with `input`. Safe to call several times in one physics frame
## (replay, tests), but only inside one: CharacterBody3D.move_and_slide() takes its
## delta from the process frame when called outside the physics step.
func simulate(input: PlayerInput) -> void:
	if not Engine.is_in_physics_frame():
		push_error("PlayerBody.simulate() must run inside a physics frame")
		return
	if health != null and not health.alive:
		var still: PlayerInput = PlayerInput.make(Vector2.ZERO, input.yaw, 0)
		still.pitch = input.pitch
		input = still
	last_input = input
	if combat != null:
		combat.begin_tick()
		state.weapon_class = combat.weapon_class()
	MovementSim.step(self, state, input, config, tick_seconds())
	_emit_events(state.events)
	if combat != null:
		combat.step(input, tick_seconds())


static func tick_seconds() -> float:
	return 1.0 / Engine.physics_ticks_per_second


## Places the body without interpolating from its old position.
func teleport(pos: Vector3, yaw: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	var weapon_class: StringName = state.weapon_class
	state = MovementState.new()
	state.weapon_class = weapon_class
	state.ground_y = pos.y
	state.yaw = yaw
	_apply_height(config.stand_height)
	reset_physics_interpolation()


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Eye height above the feet for the current stance (also the hitscan origin).
func eye_height() -> float:
	if state.mode == MovementState.Mode.SLIDE:
		return config.slide_eye_height
	if state.stance == MovementState.Stance.CROUCH:
		return config.crouch_eye_height
	return config.stand_eye_height


func collision_height() -> float:
	return _shape.height


## True if a body of `height` fits at the current position.
func can_fit_height(height: float) -> bool:
	if height <= _shape.height + 1e-4:
		return true
	var probe: CylinderShape3D = CylinderShape3D.new()
	probe.radius = _shape.radius
	probe.height = height
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (height * 0.5 + 0.01))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	query.margin = 0.0
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Changes the collider height, keeping the feet in place. Growing fails (and
## changes nothing) if something is in the way.
func set_collision_height(height: float) -> bool:
	if not can_fit_height(height):
		return false
	_apply_height(height)
	return true


func _apply_height(height: float) -> void:
	_shape.height = height
	_collider.position = Vector3(0.0, height * 0.5, 0.0)


func _emit_events(events: int) -> void:
	if events & MovementSim.Event.JUMPED:
		jumped.emit()
	if events & MovementSim.Event.LANDED:
		landed.emit(state.land_speed)
	if events & MovementSim.Event.SLIDE_STARTED:
		slide_started.emit()
	if events & MovementSim.Event.SLIDE_ENDED:
		slide_ended.emit(events & MovementSim.Event.SLIDE_CANCELLED != 0)
	if events & MovementSim.Event.MANTLE_STARTED:
		mantle_started.emit(state.mantle_height)
	if events & MovementSim.Event.STEPPED_UP:
		stepped_up.emit(state.step_up_height)
	if events & MovementSim.Event.STEPPED_DOWN:
		stepped_down.emit(state.step_down_height)
	if events & MovementSim.Event.STANCE_CHANGED:
		stance_changed.emit(state.stance)
	if events & MovementSim.Event.TACTICAL_STARTED:
		tactical_sprint_started.emit()
