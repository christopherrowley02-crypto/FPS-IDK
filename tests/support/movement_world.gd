class_name MovementWorld
extends Node3D
## Test fixture: a flat floor (top at y = 0) plus boxes added per test, and a
## PlayerBody stepped synchronously, many ticks per frame.

const PLAYER_SCENE: PackedScene = preload("res://src/sim/player/player_body.tscn")

var body: PlayerBody
var ticks_run: int = 0


func _init() -> void:
	name = "MovementWorld"
	add_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))


## Adds a static box centred at `center` with `size`. Returns it.
func add_box(center: Vector3, size: Vector3) -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	sb.add_child(shape)
	sb.position = center
	sb.collision_layer = 1
	add_child(sb)
	return sb


## A staircase climbing towards -Z: `steps` steps of `step_height`, each `step_depth`
## deep, the first riser at z = `start_z`. Returns the height of the top step.
func add_stairs(step_height: float, steps: int, step_depth: float, start_z: float,
		landing_depth: float = 3.0, width: float = 4.0) -> float:
	var far_z: float = start_z - step_depth * steps - landing_depth
	for i: int in steps:
		var top: float = step_height * (i + 1)
		var front_z: float = start_z - step_depth * i
		var depth: float = front_z - far_z
		add_box(Vector3(0, top * 0.5, front_z - depth * 0.5), Vector3(width, top, depth))
	return step_height * steps


## A box whose top face is at `top_y`, front face at z = `front_z` (player walks -Z).
func add_ledge(top_y: float, front_z: float, depth: float = 4.0, width: float = 6.0) -> StaticBody3D:
	return add_box(Vector3(0, top_y * 0.5, front_z - depth * 0.5), Vector3(width, top_y, depth))


func spawn(pos: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> PlayerBody:
	body = PLAYER_SCENE.instantiate() as PlayerBody
	body.auto_simulate = false
	add_child(body)
	body.teleport(pos, yaw)
	return body


## Puts the body back at `pos` with a fresh MovementState.
func reset(pos: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> void:
	body.teleport(pos, yaw)


## Ticks until the body is on the ground (e.g. after a teleport into the air).
func settle(limit: int = 240) -> int:
	return run_until(input(Vector2.ZERO), func(b: PlayerBody) -> bool:
		return b.state.mode == MovementState.Mode.GROUND, limit)


## Runs `count` ticks with the same input. Returns per-tick horizontal speeds.
func run(input: PlayerInput, count: int) -> PackedFloat32Array:
	var speeds: PackedFloat32Array = []
	for i: int in count:
		body.simulate(input)
		ticks_run += 1
		speeds.append(body.horizontal_speed())
	return speeds


## Runs until `predicate` (called with the body) is true or `limit` ticks pass.
## Returns the number of ticks run, or -1 if the predicate never became true.
func run_until(input: PlayerInput, predicate: Callable, limit: int) -> int:
	for i: int in limit:
		body.simulate(input)
		ticks_run += 1
		if predicate.call(body):
			return i + 1
	return -1


## Simulates one tick with `buttons` held for that tick only on top of `base`.
func tap(base: PlayerInput, buttons: int) -> void:
	var with_press: PlayerInput = base.copy()
	with_press.buttons |= buttons
	body.simulate(with_press)
	ticks_run += 1


static func input(move: Vector2, buttons: int = 0, yaw: float = 0.0) -> PlayerInput:
	return PlayerInput.make(move, yaw, buttons)
