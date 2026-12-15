class_name ControllerRumble
extends Node
## Vibrates the active gamepad on landings, slides, mantles, tactical sprint, shots
## and damage taken, while a controller is the device in use and vibration is on in
## the settings.

@export var config: RumbleConfig

var settings: InputSettings
## Last effect sent, Vector3(weak, strong, seconds), for tests and the debug overlay.
var last_effect: Vector3 = Vector3.ZERO


func attach(body: PlayerBody, input_settings: InputSettings) -> void:
	settings = input_settings
	body.landed.connect(func(speed: float) -> void: play(config.landing(speed)))
	body.slide_started.connect(func() -> void: play(config.slide))
	body.mantle_started.connect(func(_height: float) -> void: play(config.mantle))
	body.tactical_sprint_started.connect(func() -> void: play(config.tactical_sprint))


## Rumbles for the local player's shots (per weapon) and the damage it takes.
func attach_combat(combat: PlayerCombat, health: Health, visuals: ViewModelConfig) -> void:
	combat.shot_fired.connect(func(shot: ShotResult) -> void:
		var v: WeaponVisuals = visuals.visuals_for(shot.weapon_id)
		if v != null:
			play(v.shot_rumble))
	health.damaged.connect(func(_info: DamageInfo) -> void: play(config.hurt))


func play(effect: Vector3) -> void:
	if effect.z <= 0.0 or settings == null or not settings.vibration_enabled:
		return
	var tracker: InputDeviceTracker = get_node_or_null(^"/root/ActiveInput") as InputDeviceTracker
	if tracker == null or tracker.kind != InputDeviceTracker.Kind.CONTROLLER or tracker.joypad < 0:
		return
	var s: float = settings.vibration_strength
	last_effect = Vector3(effect.x * s, effect.y * s, effect.z)
	Input.start_joy_vibration(tracker.joypad, last_effect.x, last_effect.y, last_effect.z)
