class_name RangeTarget
extends Node3D
## A firing-range dummy: hit zones and health like a soldier's, the placeholder body
## that matches them, and range rules: once killed it stands up again with full
## health after RangeConfig.target_reset_time. A moving target walks back and forth
## along a track at the player's strafe speed. Changes happen in physics ticks.

var health: Health
var hitboxes: HumanoidHitboxes
var proxy: HumanoidProxy
var reset_time: float = 0.0
## Track for a moving target: the far end relative to `origin` and the speed (0: still).
var origin: Vector3 = Vector3.ZERO
var track: Vector3 = Vector3.ZERO
var speed: float = 0.0
var _effects: EffectsConfig
var _down_for: float = -1.0
var _along: float = 0.0
var _direction: float = 1.0


## A target with feet at `pos`. Add it to the tree before it is shot.
static func create(pos: Vector3, combat: CombatConfig, layout: HitboxLayout, effects: EffectsConfig,
		reset_after: float) -> RangeTarget:
	var t: RangeTarget = RangeTarget.new()
	t.name = "Target"
	t.position = pos
	t.origin = pos
	t.reset_time = reset_after
	t._effects = effects
	t.health = Health.new()
	t.health.name = "Health"
	t.health.config = combat
	t.add_child(t.health)
	t.hitboxes = HumanoidHitboxes.new()
	t.hitboxes.name = "Hitboxes"
	t.hitboxes.layout = layout
	t.hitboxes.health = t.health
	t.add_child(t.hitboxes)
	t.proxy = HumanoidProxy.new()
	t.proxy.name = "Proxy"
	t.add_child(t.proxy)
	return t


func _ready() -> void:
	proxy.setup(hitboxes, _effects)
	health.died.connect(func(_info: DamageInfo) -> void: _down_for = 0.0)


## Makes this a moving target: back and forth between its spot and `to_offset` away.
func set_track(to_offset: Vector3, move_speed: float) -> void:
	track = to_offset
	speed = move_speed


## Full health, standing, back at the start of its track.
func reset() -> void:
	_down_for = -1.0
	_along = 0.0
	_direction = 1.0
	position = origin
	reset_physics_interpolation()
	health.restore()


func _physics_process(delta: float) -> void:
	if _down_for >= 0.0:
		_down_for += delta
		if _down_for >= reset_time:
			reset()
		return
	if speed > 0.0 and track.length() > 0.0:
		_along += _direction * speed * delta / track.length()
		if _along >= 1.0 or _along <= 0.0:
			_along = clampf(_along, 0.0, 1.0)
			_direction = -_direction
		position = origin + track * _along
