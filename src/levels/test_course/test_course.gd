class_name TestCourse
extends Node3D
## Milestone 1 movement course. Every SPEC §3 movement case has a labelled station:
## a speed lane with 5 m marks, stairs at each step height, ledges either side of the
## mantle limit, a crouch tunnel and a slide-only gap, jump gaps for walk / sprint /
## tactical sprint, a 25° ramp and pillars for strafing. Grey-box geometry is built at
## load by CourseBuilder (placeholder art, see docs/ASSETS_NEEDED.md). The numbers here
## are the course layout, not balance: movement values live in data/movement/movement.tres.

const SPAWN_POSITION: Vector3 = Vector3(0, 0, 2)
const SPAWN_YAW: float = 0.0
const HALF_SIZE: float = 50.0
const RANGE_SCENE: String = "res://src/levels/firing_range/firing_range.tscn"

## Lane x positions and fronts (the player starts facing -Z).
const STAIR_HEIGHTS: Array[float] = [0.15, 0.25, 0.35, 0.45]
const LEDGE_HEIGHTS: Array[float] = [0.9, 1.2, 1.4, 1.6, 2.0]
const JUMP_GAPS: Array[float] = [2.5, 3.5, 4.5]
const JUMP_GAP_NOTES: PackedStringArray = ["walk", "sprint", "tactical sprint"]

@onready var geometry: Node3D = $Geometry
@onready var player: LocalPlayer = $LocalPlayer
@onready var options: GameMenu = $Ui/Menu

var builder: CourseBuilder


func _ready() -> void:
	builder = CourseBuilder.new(geometry)
	_build()
	builder.finish()
	options.set_player(player)
	options.reset_requested.connect(_on_reset_requested)
	options.add_level_option(&"range", func() -> String: return "Go to the firing range",
			func() -> void: get_tree().change_scene_to_file.call_deferred(RANGE_SCENE))
	player.place(SPAWN_POSITION, SPAWN_YAW)


func _config() -> MovementConfig:
	return player.body.config


func _on_reset_requested() -> void:
	player.request_respawn(SPAWN_POSITION, SPAWN_YAW)


func _build() -> void:
	var b: CourseBuilder = builder
	# Floor and perimeter walls.
	b.box(Vector3(0, -0.5, 0), Vector3(HALF_SIZE * 2, 1, HALF_SIZE * 2), CourseBuilder.Mat.FLOOR)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(side * (HALF_SIZE + 0.5), 2, 0), Vector3(1, 4, HALF_SIZE * 2 + 2), CourseBuilder.Mat.WALL)
		b.box(Vector3(0, 2, side * (HALF_SIZE + 0.5)), Vector3(HALF_SIZE * 2, 4, 1), CourseBuilder.Mat.WALL)
	_speed_lane()
	_stairs()
	_ledges()
	_tunnels()
	_jump_gaps()
	_ramp_and_pillars()


## Straight lane ahead of the spawn: a mark every 5 m, a number every 10 m.
func _speed_lane() -> void:
	builder.strip(Vector2(SPAWN_POSITION.x, SPAWN_POSITION.z), Vector2(1.4, 0.15))
	builder.label(Vector3(SPAWN_POSITION.x, 2.6, SPAWN_POSITION.z - 1), "SPEED LANE  (marks every 5 m)", 40)
	for i: int in range(1, 10):
		var z: float = SPAWN_POSITION.z - i * 5.0
		builder.strip(Vector2(SPAWN_POSITION.x, z), Vector2(3.0, 0.12))
		if i % 2 == 0:
			builder.label(Vector3(SPAWN_POSITION.x + 1.8, 0.4, z), "%d m" % (i * 5))


## Stairs left of the lane, one flight per step height. 0.45 m is above the step-up
## limit, so each step there takes a jump (which mantles it).
func _stairs() -> void:
	for i: int in STAIR_HEIGHTS.size():
		var h: float = STAIR_HEIGHTS[i]
		var x: float = -5.0 - i * 4.0
		var top: float = builder.stairs(x, -6.0, h, 6, 0.4, 3.0, 3.0)
		var note: String = "\ntoo high to step: jump to mantle" if h > _config().max_step_height else ""
		builder.label(Vector3(x, top + 2.4, -6.0 - 2.4 - 3.0), "steps %.2f m%s" % [h, note], 36)


## Ledges right of the lane, either side of the mantle limit (1.4 m in the SPEC).
func _ledges() -> void:
	for i: int in LEDGE_HEIGHTS.size():
		var h: float = LEDGE_HEIGHTS[i]
		var x: float = 5.0 + i * 3.5
		builder.block(x, -7.5, Vector2(2.5, 3.0), h)
		var note: String = "\njump to mantle" if h <= _config().mantle_max_height else "\ntoo high to mantle"
		builder.label(Vector3(x, h + 0.9, -6.0), "ledge %.1f m%s" % [h, note], 36)


## A 1.5 m tunnel (crouch fits, standing does not) and a 1.1 m gap that only a
## slide fits under (crouched, you crawl).
func _tunnels() -> void:
	_tunnel(-7.0, -22.0, 1.5, 6.0, "crouch tunnel 1.5 m")
	_tunnel(-13.0, -22.0, 1.1, 2.5, "slide gap 1.1 m")


func _tunnel(x: float, front_z: float, clearance: float, length: float, text: String) -> void:
	var inner: float = 2.4
	var wall: float = 0.4
	var roof: float = 0.4
	var mid_z: float = front_z - length * 0.5
	builder.box(Vector3(x, clearance + roof * 0.5, mid_z), Vector3(inner + wall * 2, roof, length), CourseBuilder.Mat.WALL)
	for side: float in [-1.0, 1.0]:
		builder.box(Vector3(x + side * (inner + wall) * 0.5, clearance * 0.5, mid_z), Vector3(wall, clearance, length),
				CourseBuilder.Mat.WALL)
	builder.label(Vector3(x, clearance + roof + 0.6, front_z), text, 36)


## Pairs of 1 m platforms with a gap between them, open at the sides so a miss can
## walk out. Gaps sized for a walking, sprinting and tactical-sprinting jump.
func _jump_gaps() -> void:
	for i: int in JUMP_GAPS.size():
		var x: float = 6.0 + i * 5.0
		var front: float = -20.0
		var depth: float = 5.0
		builder.block(x, front - depth * 0.5, Vector2(3.0, depth), 1.0)
		var far_front: float = front - depth - JUMP_GAPS[i]
		builder.block(x, far_front - depth * 0.5, Vector2(3.0, depth), 1.0)
		builder.label(Vector3(x, 2.6, front - depth), "gap %.1f m\n%s" % [JUMP_GAPS[i], JUMP_GAP_NOTES[i]], 36)


## A 25° ramp up to a 2 m platform, and a grid of pillars for strafing and peeking.
func _ramp_and_pillars() -> void:
	builder.ramp(-9.0, -36.0, 25.0, 2.0, 4.0, 4.0)
	builder.label(Vector3(-9.0, 4.4, -40.0), "ramp 25°", 36)
	for row: int in 3:
		for col: int in 4:
			builder.block(6.0 + col * 3.0, -40.0 - row * 3.0, Vector2(0.6, 0.6), 2.5, CourseBuilder.Mat.WALL)
	builder.label(Vector3(10.5, 3.4, -40.0), "strafe pillars", 36)
