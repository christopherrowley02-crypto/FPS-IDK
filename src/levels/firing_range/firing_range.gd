class_name FiringRange
extends Node3D
## Milestone 2 firing range. A lane of dummies at distances either side of each
## weapon's damage drop-off (H-5 at 18 m, MK4 at 40 m), cover panels of every bullet
## surface with dummies behind them, a target moving at strafe speed, a muzzle-check
## wall, and a sentry that can return fire (off by default) to try the damage
## indicator. The TTK readout compares each kill with the TTK table. Targets stand up
## again after a kill. The numbers here are the range's layout, not balance: weapon
## values live in data/weapons/, range rules in data/levels/firing_range.tres.
## Grey-box geometry built at load (placeholder art, docs/ASSETS_NEEDED.md).

const SPAWN_POSITION: Vector3 = Vector3(0, 0, 0)
const SPAWN_YAW: float = 0.0
const HALF_WIDTH: float = 30.0
const LENGTH: float = 120.0
## Distance lane: metres ahead of the firing line, and each dummy's sideways offset
## so none hides another from the firing line.
const LANE_DISTANCES: Array[float] = [5.0, 10.0, 15.0, 20.0, 30.0, 45.0, 60.0, 80.0]
const LANE_OFFSETS: Array[float] = [-2.0, 2.0, -3.0, 3.0, -4.0, 4.0, -5.0, 5.0]
## Cover lane, left: one chest-high panel per surface (thickness in metres) with a
## dummy close behind it, so its head shows over the top and a shot at its chest
## from anywhere on the firing line goes through the panel.
const COVER_X: Array[float] = [-12.0, -16.0, -20.0]
const COVER_SURFACES: Array[StringName] = [&"wood", &"sheet_metal", &"concrete"]
const COVER_THICKNESS: Array[float] = [0.05, 0.03, 0.3]
const COVER_MATS: Array[CourseBuilder.Mat] = [CourseBuilder.Mat.WOOD, CourseBuilder.Mat.METAL,
		CourseBuilder.Mat.CONCRETE]
const COVER_Z: float = -12.0
const COVER_SIZE: Vector2 = Vector2(2.0, 1.5)
const COVER_DUMMY_BEHIND: float = 0.5
## Moving target, right.
const MOVER_START: Vector3 = Vector3(10, 0, -25)
## Muzzle check, right of the spawn: a wall between the eye and a hip-fired muzzle.
const MUZZLE_WALL_X: float = 6.0
const MUZZLE_WALL_TOP: float = 1.51
const MUZZLE_WALL_FACE_Z: float = -1.5
const MUZZLE_MARK_Z: float = -0.7
const MUZZLE_TARGET: Vector3 = Vector3(6, 0, -16)
const SENTRY_POSITION: Vector3 = Vector3(-14, 0, -40)
const COURSE_SCENE: String = "res://src/levels/test_course/test_course.tscn"

@export var config: RangeConfig
@export var effects: EffectsConfig

@onready var geometry: Node3D = $Geometry
@onready var player: LocalPlayer = $LocalPlayer
@onready var options: GameMenu = $Ui/Menu
@onready var readout: TtkReadout = $Ui/TtkReadout

var builder: CourseBuilder
var targets: Array[RangeTarget] = []
var mover: RangeTarget
var sentry: PlayerBody
var sentry_input: SentryInput
var meter: TtkMeter
var _sentry_down_for: float = -1.0


func _ready() -> void:
	builder = CourseBuilder.new(geometry)
	_build()
	builder.finish()
	_add_targets()
	_add_sentry()
	meter = TtkMeter.new(player.weapon_choices, player.health.config.max_health, Engine.physics_ticks_per_second)
	meter.watch(player.combat)
	readout.attach(meter, player.combat)
	readout.keep_clear = [player.controls_help]
	options.set_player(player)
	options.reset_requested.connect(_on_back_to_start)
	options.add_level_option(&"return_fire",
			func() -> String: return "Return fire: %s" % ("on" if sentry_input.enabled else "off"),
			func() -> void: sentry_input.enabled = not sentry_input.enabled)
	options.add_level_option(&"reset_targets", func() -> String: return "Reset targets", reset_targets)
	options.add_level_option(&"course", func() -> String: return "Go to the movement course",
			func() -> void: get_tree().change_scene_to_file.call_deferred(COURSE_SCENE))
	player.health.died.connect(_on_player_down)
	player.health.restored.connect(func() -> void: options.set_title(""))
	player.place(SPAWN_POSITION, SPAWN_YAW)


func _physics_process(delta: float) -> void:
	if _sentry_down_for >= 0.0:
		_sentry_down_for += delta
		if _sentry_down_for >= config.target_reset_time:
			_reset_sentry()


## Every target and the sentry stand up with full health; holes and readings clear.
func reset_targets() -> void:
	for t: RangeTarget in targets:
		t.reset()
	_reset_sentry()
	player.effects.clear()
	meter.clear()


func _on_back_to_start() -> void:
	player.request_respawn(SPAWN_POSITION, SPAWN_YAW)


func _build() -> void:
	var b: CourseBuilder = builder
	var mid_z: float = -LENGTH * 0.5 + 10.0
	b.box(Vector3(0, -0.5, mid_z), Vector3(HALF_WIDTH * 2, 1, LENGTH + 20), CourseBuilder.Mat.FLOOR)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(side * (HALF_WIDTH + 0.5), 2.5, mid_z), Vector3(1, 5, LENGTH + 20), CourseBuilder.Mat.WALL)
	b.box(Vector3(0, 4, -LENGTH + 0.5), Vector3(HALF_WIDTH * 2, 8, 1), CourseBuilder.Mat.WALL)
	b.box(Vector3(0, 2.5, 20.5), Vector3(HALF_WIDTH * 2, 5, 1), CourseBuilder.Mat.WALL)
	b.strip(Vector2(0, -0.6), Vector2(HALF_WIDTH * 2 - 2, 0.12))
	var sign: Label3D = b.label(Vector3(0, 5.0, -LENGTH + 1.2), "FIRING RANGE", 96)
	sign.pixel_size = 0.03
	for i: int in LANE_DISTANCES.size():
		var d: float = LANE_DISTANCES[i]
		b.strip(Vector2(LANE_OFFSETS[i], -d), Vector2(1.6, 0.12))
		b.label(Vector3(LANE_OFFSETS[i], 2.4, -d), "%d m" % roundi(d), 64 if d < 40.0 else 96)
	for i: int in COVER_X.size():
		var surface: SurfaceConfig = player.combat.config.surface(COVER_SURFACES[i])
		b.surface_box(Vector3(COVER_X[i], COVER_SIZE.y * 0.5, COVER_Z),
				Vector3(COVER_SIZE.x, COVER_SIZE.y, COVER_THICKNESS[i]), COVER_SURFACES[i], COVER_MATS[i])
		var note: String = "stops bullets"
		if surface != null and surface.penetrable:
			note = "bullets pass, %d%% damage" % roundi(surface.damage_multiplier * 100.0)
		b.label(Vector3(COVER_X[i], 2.8, COVER_Z), "%s\n%s" % [String(COVER_SURFACES[i]).replace("_", " "), note], 40)
	b.box(Vector3(MUZZLE_WALL_X, MUZZLE_WALL_TOP * 0.5, MUZZLE_WALL_FACE_Z - 0.1), Vector3(2.5, MUZZLE_WALL_TOP, 0.2),
			CourseBuilder.Mat.CONCRETE)
	b.strip(Vector2(MUZZLE_WALL_X, MUZZLE_MARK_Z), Vector2(0.8, 0.3))
	b.label(Vector3(MUZZLE_WALL_X, 2.3, MUZZLE_WALL_FACE_Z), "MUZZLE CHECK: stand on the mark\nhip fire hits the wall, aim to clear it", 32)
	b.strip(Vector2(MOVER_START.x + config.mover_span * 0.5, MOVER_START.z), Vector2(config.mover_span + 1.0, 0.12))
	b.label(Vector3(MOVER_START.x + config.mover_span * 0.5, 2.6, MOVER_START.z),
			"moving target %.1f m/s" % config.mover_speed, 48)
	b.label(SENTRY_POSITION + Vector3(0, 2.6, 0), "SENTRY: return fire from the menu", 48)


func _add_targets() -> void:
	var points: Array[Vector3] = []
	for i: int in LANE_DISTANCES.size():
		points.append(Vector3(LANE_OFFSETS[i], 0, -LANE_DISTANCES[i]))
	for x: float in COVER_X:
		points.append(Vector3(x, 0, COVER_Z - COVER_DUMMY_BEHIND))
	points.append(MUZZLE_TARGET)
	for p: Vector3 in points:
		targets.append(_target(p))
	mover = _target(MOVER_START)
	mover.set_track(Vector3(config.mover_span, 0, 0), config.mover_speed)
	targets.append(mover)


func _target(pos: Vector3) -> RangeTarget:
	var t: RangeTarget = RangeTarget.create(pos, player.health.config, player.combat.hitboxes.layout, effects,
			config.target_reset_time)
	geometry.add_child(t)
	return t


func _add_sentry() -> void:
	sentry = (load("res://src/sim/player/soldier.tscn") as PackedScene).instantiate() as PlayerBody
	sentry.name = "Sentry"
	add_child(sentry)
	var to_player: Vector3 = SPAWN_POSITION - SENTRY_POSITION
	sentry.teleport(SENTRY_POSITION, atan2(-to_player.x, -to_player.z))
	sentry.combat.unlimited_reserve = true
	sentry.combat.equip_now([config.sentry_weapon])
	var proxy: HumanoidProxy = HumanoidProxy.new()
	proxy.name = "Proxy"
	sentry.add_child(proxy)
	proxy.setup(sentry.combat.hitboxes, effects)
	sentry_input = SentryInput.new(config, sentry, player.body, 7)
	sentry.input_provider = sentry_input
	sentry.health.died.connect(func(_info: DamageInfo) -> void: _sentry_down_for = 0.0)
	player.watch_shooter(sentry.combat)


func _reset_sentry() -> void:
	_sentry_down_for = -1.0
	var to_player: Vector3 = SPAWN_POSITION - SENTRY_POSITION
	sentry.teleport(SENTRY_POSITION, atan2(-to_player.x, -to_player.z))
	sentry.health.restore()
	sentry.combat.refill()


## Return fire killed the player: the menu opens on Back to start, which is the
## player's choice (the range has no automatic respawn).
func _on_player_down(_info: DamageInfo) -> void:
	options.set_title("You are down: return fire got you")
	options.open(&"reset")
