class_name SentryInput
extends InputProvider
## Return fire for the firing range: drives a soldier through the same input
## interface as a player. While on, it turns to the player, raises its sights when it
## sees them and, once it has seen them for the reaction time, fires bursts at their chest with a fresh random aim
## error each burst. It does not see through walls and never fires at the dead.

var config: RangeConfig
var body: PlayerBody
var target: PlayerBody
var enabled: bool = false

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _seen_for: float = 0.0
var _cycle: float = 0.0
var _error: Vector2 = Vector2.ZERO


func _init(range_config: RangeConfig, sentry: PlayerBody, player: PlayerBody, seed_value: int) -> void:
	config = range_config
	body = sentry
	target = player
	_rng.seed = seed_value


func input_for_tick(_tick: int) -> PlayerInput:
	var dt: float = PlayerBody.tick_seconds()
	var eye: Vector3 = body.combat.eye_position()
	var aim_at: Vector3 = target.global_position + Vector3.UP * config.sentry_aim_height
	var d: Vector3 = (aim_at - eye).normalized()
	var cmd: PlayerInput = PlayerInput.make(Vector2.ZERO, atan2(-d.x, -d.z), 0)
	cmd.pitch = asin(clampf(d.y, -1.0, 1.0))
	var target_alive: bool = target.health == null or target.health.alive
	if not enabled or not target_alive or not _can_see(eye, aim_at):
		_seen_for = 0.0
		_cycle = 0.0
		return cmd
	_seen_for += dt
	cmd.buttons |= PlayerInput.ADS
	if _seen_for < config.sentry_reaction_time:
		return cmd
	var period: float = config.sentry_burst_time + config.sentry_pause_time
	if _cycle == 0.0:
		_error = Vector2(_rng.randfn(0.0, config.sentry_aim_error_deg), _rng.randfn(0.0, config.sentry_aim_error_deg))
	cmd.yaw += deg_to_rad(_error.x)
	cmd.pitch += deg_to_rad(_error.y)
	if _cycle < config.sentry_burst_time:
		cmd.buttons |= PlayerInput.FIRE
	_cycle += dt
	if _cycle >= period:
		_cycle = 0.0
	return cmd


func _can_see(eye: Vector3, point: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, point, PhysicsLayers.WORLD,
			[body.get_rid()])
	return body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
