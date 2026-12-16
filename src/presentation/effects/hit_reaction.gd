class_name HitReaction
extends RefCounted
## How a body visibly takes a hit, for whatever draws it (HumanoidProxy now, rigged
## characters later). Each hit pushes the body along the shot and rocks it back on a
## damped spring, so it jolts and recovers; headshots rock it further. Both are capped
## small, so the body never strays far from its hit zones. A kill topples it away from
## the shooter, speeding up like a real fall and settling with a small bounce; a fresh
## life stands it back up. Presentation only. Values in EffectsConfig ("Hit reactions").

var config: EffectsConfig
## Current push (metres) and lean (axis × radians), in the body's local space.
var push: Vector3 = Vector3.ZERO
var lean: Vector3 = Vector3.ZERO
## True while showing a kill.
var fallen: bool = false
## How far the topple has gone: 0 standing, 1 on the ground (briefly past 1 while the
## landing bounce plays out).
var fall_progress: float = 0.0
## Axis the body topples around (local, horizontal).
var fall_axis: Vector3 = Vector3.RIGHT

var _push_vel: Vector3 = Vector3.ZERO
var _lean_vel: Vector3 = Vector3.ZERO
var _fall_time: float = 0.0


func _init(effects: EffectsConfig) -> void:
	config = effects


## A non-lethal hit for `damage` HP travelling along `direction` (local space).
func hit(direction: Vector3, damage: float, head: bool) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 1e-8:
		return
	flat = flat.normalized()
	var share: float = damage / 100.0
	_push_vel += flat * config.flinch_push * share
	var lean_rate: float = deg_to_rad(config.flinch_lean_deg) * share * (config.flinch_head_lean_scale if head else 1.0)
	_lean_vel += Vector3.UP.cross(flat) * lean_rate


## A killing hit travelling along `direction` (local space): fall away from it.
func kill(direction: Vector3) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() > 1e-8:
		fall_axis = Vector3.UP.cross(flat.normalized())
	fallen = true
	_fall_time = 0.0


## A fresh life: stand back up.
func revive() -> void:
	fallen = false


func advance(delta: float) -> void:
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 240.0)
		left -= dt
		_push_vel += (-config.flinch_stiffness * push - config.flinch_damping * _push_vel) * dt
		push += _push_vel * dt
		_lean_vel += (-config.flinch_stiffness * lean - config.flinch_damping * _lean_vel) * dt
		lean += _lean_vel * dt
	push = push.limit_length(config.flinch_max_push)
	lean = lean.limit_length(deg_to_rad(config.flinch_max_lean_deg))
	var fall_time: float = maxf(config.fall_time, 1e-3)
	if fallen:
		_fall_time += delta
		fall_progress = _fall_time / fall_time
	else:
		fall_progress = maxf(minf(fall_progress, 1.0) - delta / fall_time, 0.0)


## Share of a full topple (0..1, plus the bounce) to draw now.
func topple() -> float:
	if not fallen:
		return smoothstep(0.0, 1.0, fall_progress)
	if fall_progress <= 1.0:
		return fall_progress * fall_progress  # speeds up like a fall
	var settle: float = minf((_fall_time - config.fall_time) / maxf(config.fall_bounce_time, 1e-3), 1.0)
	return 1.0 - config.fall_bounce * sin(PI * settle) * (1.0 - settle)


## The body's transform for this frame, in its local space: rocked about `pivot`
## (the feet for a rigid body; a skeleton would rock its spine instead), pushed, then
## toppled about the feet (the origin).
func pose(pivot: Vector3) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	if lean.length_squared() > 1e-10:
		var lean_basis: Basis = Basis(lean.normalized(), lean.length())
		t = Transform3D(Basis.IDENTITY, pivot) * Transform3D(lean_basis, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)
	t = Transform3D(Basis.IDENTITY, push) * t
	var angle: float = config.fall_angle_deg * topple()
	if absf(angle) > 1e-5:
		t = Transform3D(Basis(fall_axis, deg_to_rad(angle)), Vector3.ZERO) * t
	return t
