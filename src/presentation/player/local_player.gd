class_name LocalPlayer
extends Node
## The local player's rig: the simulated soldier (PlayerBody with Health, hit zones
## and weapons), the devices that drive it (with the player's saved settings), the
## first-person camera and weapon, shot effects, sound, rumble and the HUD.
## Milestone 3 spawns it through the match and network code.

## Weapons the menus offer for the two loadout slots.
@export var weapon_choices: Array[WeaponConfig] = []

@onready var body: PlayerBody = $Body
@onready var combat: PlayerCombat = $Body/Combat
@onready var health: Health = $Body/Health
@onready var input: LocalInputCollector = $Input
@onready var camera: FirstPersonCamera = $Camera
@onready var view_model: ViewModel = $Camera/ViewModel
@onready var effects: ImpactEffects = $Effects
@onready var weapon_audio: WeaponAudio = $WeaponAudio
@onready var audio: MovementAudio = $Audio
@onready var rumble: ControllerRumble = $Rumble
@onready var reticle: Reticle = $Hud/Reticle
@onready var scope: ScopeOverlay = $Hud/ScopeOverlay
@onready var hit_marker: HitMarker = $Hud/HitMarker
@onready var damage_indicator: DamageIndicator = $Hud/DamageIndicator
@onready var health_bar: HealthBar = $Hud/HealthBar
@onready var weapon_status: WeaponStatus = $Hud/WeaponStatus
@onready var touch: TouchControls = $Hud/TouchControls
@onready var controls_help: ControlsHelp = $Hud/ControlsHelp
@onready var debug_lines: MovementDebugLines = $DebugLines

var _pending_spawn: bool = false
var _spawn_position: Vector3 = Vector3.ZERO
var _spawn_yaw: float = 0.0


func _ready() -> void:
	input.body = body
	body.input_provider = input.provider
	var store: UserSettings = get_node_or_null(^"/root/Settings") as UserSettings
	if store != null:
		input.use_user_settings(store)
		touch.set_touch_layout(store.touch_layout())
		store.touch_layout_changed.connect(func() -> void: touch.set_touch_layout(store.touch_layout()))
		store.controller_layout_changed.connect(controls_help.refresh)
		store.input_changed.connect(touch.release_all)
	camera.attach(body, input)
	view_model.attach(body, input)
	camera.view_model = view_model
	effects.view_model = view_model
	effects.watch(combat, true)
	weapon_audio.attach(combat, health)
	combat.shot_fired.connect(_on_shot)
	audio.attach(body)
	rumble.attach(body, input.settings)
	rumble.attach_combat(combat, health, view_model.config)
	reticle.attach(body, camera)
	scope.attach(view_model)
	hit_marker.attach(combat)
	damage_indicator.attach(body, health, input)
	health_bar.attach(health)
	weapon_status.attach(combat)
	touch.set_collector(input)
	touch.auto_fire_probe = enemy_under_crosshair
	controls_help.collector = input
	controls_help.refresh()
	debug_lines.body = body
	debug_lines.collector = input


## True if a living target's hit zone is under the crosshair, within the weapon's
## range and not behind level geometry (touch auto-fire). Teams arrive with the match
## in Milestone 3; until then every other soldier and range target counts.
func enemy_under_crosshair() -> bool:
	var w: WeaponConfig = combat.weapon()
	if w == null or not health.alive:
		return false
	var from: Vector3 = camera.global_position
	var to: Vector3 = from - camera.global_basis.z * w.max_range
	var exclude: Array[RID] = [body.get_rid()]
	exclude.append_array(combat.hitboxes.rids())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to,
			PhysicsLayers.WORLD | PhysicsLayers.HITBOXES, exclude)
	query.collide_with_areas = true
	var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(query)
	var box: Hitbox = hit.get("collider") as Hitbox if not hit.is_empty() else null
	return box != null and box.health != null and box.health.alive and box.health != health


## Places the player now. Only for level setup, before the simulation runs.
func place(pos: Vector3, yaw: float) -> void:
	_spawn_position = pos
	_spawn_yaw = yaw
	_apply_spawn()


## Moves the player at the start of the next physics tick (gameplay state only
## changes in ticks).
func request_respawn(pos: Vector3, yaw: float) -> void:
	_spawn_position = pos
	_spawn_yaw = yaw
	_pending_spawn = true


func _physics_process(_delta: float) -> void:
	if _pending_spawn:
		_pending_spawn = false
		_apply_spawn()


## A fresh start: full health and ammo, weapons as they are.
func _apply_spawn() -> void:
	body.teleport(_spawn_position, _spawn_yaw)
	health.restore()
	combat.refill()
	input.set_view(_spawn_yaw, 0.0)
	camera.snap()
	view_model.snap()


## Each of the player's shots rolls the camera a little, to a random side.
func _on_shot(shot: ShotResult) -> void:
	var v: WeaponVisuals = view_model.config.visuals_for(shot.weapon_id)
	if v != null:
		camera.kick(v.camera_roll_deg * (1.0 if randf() < 0.5 else -1.0))


## Shows and plays another soldier's shots (range targets that shoot back; in
## Milestone 3 every other player).
func watch_shooter(other: PlayerCombat) -> void:
	effects.watch(other, false)
	weapon_audio.watch_remote(other)


## Equips weapon_choices[first] and [second] on the next tick.
func choose_loadout(first: int, second: int) -> void:
	combat.request_loadout([weapon_choices[first], weapon_choices[second]])


## Index in weapon_choices of the weapon in loadout slot `slot`, or -1.
func loadout_choice(slot: int) -> int:
	if slot >= combat.loadout.size():
		return -1
	return weapon_choices.find(combat.loadout[slot])
