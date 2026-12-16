extends TestCase
## First-person weapon presentation, driven tick by tick from the simulation: the
## camera's weapon zoom and recoil offset (the screen centre is where the next
## unspread shot goes), sight alignment, the scope, the kick spring, reload and swap
## poses, the reticle, hit markers and sounds, the damage indicator, health and ammo,
## and pooled impact effects. Cameras and models are advanced by hand.

const FRAME: float = 1.0 / 60.0
const CAMERA_CONFIG: CameraConfig = preload("res://data/camera/camera.tres")
const VIEW_CONFIG: ViewModelConfig = preload("res://data/presentation/view_model.tres")
const HUD: HudConfig = preload("res://data/presentation/hud.tres")
const FX: EffectsConfig = preload("res://data/presentation/effects.tres")
const AUDIO: CombatAudioConfig = preload("res://data/presentation/combat_audio.tres")
const MK4: WeaponConfig = CombatWorld.MK4
const H5: WeaponConfig = CombatWorld.H5
const R700: WeaponConfig = CombatWorld.R700

var _w: CombatWorld
var _cam: FirstPersonCamera
var _vm: ViewModel
var _layer: CanvasLayer


func before_each() -> void:
	_w = CombatWorld.new()
	add_child(_w)
	await wait_physics_ticks(1)


func after_each() -> void:
	_w.free()


## A soldier at `pos` facing -Z with a camera and view model, all advanced by hand.
func _rig(weapons: Array[WeaponConfig], pos: Vector3 = Vector3.ZERO) -> void:
	_w.spawn_soldier(weapons, pos)
	_w.settle()
	_cam = FirstPersonCamera.new()
	_cam.config = CAMERA_CONFIG
	_w.add_child(_cam)
	_cam.set_process(false)
	_vm = ViewModel.new()
	_vm.config = VIEW_CONFIG
	_cam.add_child(_vm)
	_vm.set_process(false)
	_cam.attach(_w.body, null)
	_vm.attach(_w.body, null)
	_cam.view_model = _vm
	_layer = CanvasLayer.new()
	_w.add_child(_layer)
	_frame()


func _frame(n: int = 1) -> void:
	for i: int in n:
		_cam.advance(FRAME, 1.0)
		_vm.advance(FRAME, 1.0)


func _held(buttons: int) -> PlayerInput:
	return MovementWorld.input(Vector2.ZERO, buttons)


func _health() -> Health:
	return _w.body.get_node(^"Health") as Health


func _audio() -> WeaponAudio:
	var audio: WeaponAudio = WeaponAudio.new()
	audio.config = AUDIO
	audio.view_model_config = VIEW_CONFIG
	_w.add_child(audio)
	audio.set_process(false)
	audio.attach(_w.combat, _health())
	return audio


## Holds the trigger (with `extra` buttons) until one more shot has been fired.
func _fire_one(extra: int = 0) -> ShotResult:
	var shots: Array[ShotResult] = []
	var record: Callable = func(s: ShotResult) -> void: shots.append(s)
	_w.combat.shot_fired.connect(record)
	for i: int in 120:
		_w.body.simulate(_held(PlayerInput.FIRE | extra))
		if not shots.is_empty():
			break
	_w.combat.shot_fired.disconnect(record)
	return shots[0] if not shots.is_empty() else null


func test_aiming_zooms_by_the_weapon_zoom_over_its_ads_time() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	var ticks: int = ceili(MK4.ads_time * 60.0 - 1e-6)
	_w.run(_held(PlayerInput.ADS), ticks / 2)
	_frame()
	var aim: float = _w.combat.state.aim
	assert_between(aim, 0.3, 0.7, "half way up")
	assert_near(_cam.zoom, lerpf(1.0, MK4.ads_zoom, smoothstep(0.0, 1.0, aim)), 1e-4)
	_w.run(_held(PlayerInput.ADS), ticks - ticks / 2)
	_frame()
	assert_near(_w.combat.state.aim, 1.0, 1e-6, "fully aimed after ads_time")
	assert_near(_cam.zoom, MK4.ads_zoom, 1e-4, "the weapon's zoom")
	_frame(60)  # the lens snap on seating eases off
	var hip_v: float = CAMERA_CONFIG.vertical_fov_deg(CAMERA_CONFIG.fov_16_9_deg)
	var zoomed: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(hip_v) * 0.5) / MK4.ads_zoom))
	assert_near(_cam.fov, zoomed, 0.01, "the weapon's zoom")
	_w.run(_held(0), ticks)
	_frame()
	assert_near(_cam.zoom, 1.0, 1e-6, "back to the hip FOV")


func test_the_screen_centre_is_where_the_next_unspread_shot_goes() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	_w.run(_held(PlayerInput.ADS), 30)
	_w.run(_held(PlayerInput.ADS | PlayerInput.FIRE), 20)
	assert_true(_w.combat.aim_offset().length() > 0.5, "recoil has built up")
	var shots: Array[ShotResult] = []
	_w.combat.shot_fired.connect(func(s: ShotResult) -> void: shots.append(s))
	var centre: Vector3 = Vector3.ZERO
	for i: int in 10:
		_frame()
		centre = -_cam.global_basis.z
		_w.body.simulate(_held(PlayerInput.ADS | PlayerInput.FIRE))
		if not shots.is_empty():
			break
	assert_eq(shots.size(), 1)
	assert_near(rad_to_deg(centre.angle_to(shots[0].direction)), 0.0, 0.001,
			"camera shows recoil exactly; aimed shots have no spread")


func test_iron_sights_line_up_on_the_screen_centre_when_aimed() -> void:
	for w: WeaponConfig in [MK4, H5]:
		await wait_physics_ticks(1)
		_w.reset_world()
		_rig([w])
		_w.run(_held(PlayerInput.ADS), 60)
		_frame(90)  # the sights seat with a small settle; measure at rest
		var v: WeaponVisuals = VIEW_CONFIG.visuals_for(w.id)
		var sight: Node3D = _vm.model().get_node(^"Sight") as Node3D
		var local: Vector3 = _cam.global_transform.affine_inverse() * sight.global_position
		assert_near(local.x, 0.0, 1e-4, "%s sight centred" % w.id)
		assert_near(local.y, 0.0, 1e-4, "%s sight on the eye line" % w.id)
		assert_near(local.z, -v.ads_eye_distance, 1e-4, "%s sight distance" % w.id)
		var muzzle: Node3D = _vm.model().get_node(^"Muzzle") as Node3D
		var front: Vector3 = _cam.global_transform.affine_inverse() * muzzle.global_position
		assert_true(front.z < local.z, "%s points away from the eye" % w.id)


func test_the_scope_covers_the_screen_and_zooms_only_once_raised() -> void:
	await wait_physics_ticks(1)
	_rig([R700])
	var v: WeaponVisuals = VIEW_CONFIG.visuals_for(&"r700")
	var scope: ScopeOverlay = ScopeOverlay.new()
	scope.config = HUD
	_layer.add_child(scope)
	scope.attach(_vm)
	while _w.combat.state.aim < v.scope_from_aim - 0.05:
		_w.body.simulate(_held(PlayerInput.ADS))
	_frame()
	assert_false(_vm.scoped)
	assert_true(_vm.model().visible, "rifle still shown while it comes up")
	assert_near(_cam.zoom, 1.0, 1e-6, "no zoom before the scope")
	_w.run(_held(PlayerInput.ADS), 60)
	_frame()
	await wait_frames(2)
	assert_true(_vm.scoped)
	assert_false(_vm.model().visible, "the model hides behind the scope")
	assert_true(scope.visible, "scope overlay shown")
	assert_near(_cam.zoom, R700.ads_zoom, 1e-4)


func test_shots_kick_the_model_and_the_spring_settles() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	_frame(10)
	var rest: Transform3D = _vm.model().transform
	assert_not_null(_fire_one())
	_frame(3)
	assert_true(_vm.model().position.z > rest.origin.z + 0.005, "kicked back towards the eye")
	_frame(120)
	assert_near(_vm.model().position.distance_to(rest.origin), 0.0, 0.001, "back at rest")


func test_reload_drops_the_magazine_and_a_swap_lowers_the_weapon() -> void:
	await wait_physics_ticks(1)
	_rig([MK4, H5])
	var v: WeaponVisuals = VIEW_CONFIG.visuals_for(&"mk4")
	assert_not_null(_fire_one())
	_w.tap(_held(0), PlayerInput.RELOAD)
	assert_true(_w.combat.state.is_reloading())
	_w.run(_held(0), roundi(MK4.tactical_mag_in_time * 0.5 * 60.0))
	_frame()
	var mag: Node3D = _vm.model().get_node(^"Magazine") as Node3D
	assert_true(mag.position.y < -0.9 * v.magazine_drop, "magazine out half way to mag-in")
	_w.run(_held(0), ceili(MK4.tactical_reload_time * 60.0))
	_frame(120)
	assert_false(_w.combat.state.is_reloading())
	assert_near(mag.position.y, 0.0, 1e-6, "magazine back in")
	assert_true(mag.visible)
	var rest_y: float = _vm.model().position.y
	_w.tap(_held(0), PlayerInput.SWAP)
	_w.run(_held(0), roundi(MK4.lower_time * 0.5 * 60.0))
	_frame()
	assert_true(_vm.model().position.y < rest_y - 0.05, "lowering")
	_w.run(_held(0), ceili((MK4.lower_time + H5.raise_time) * 60.0) + 2)
	_frame()
	assert_eq(String(_vm.model().name), "H5", "the H-5 is in hand")
	assert_true(_vm.model().visible)


func test_reticle_lines_sit_on_the_hip_fire_cone_and_fade_when_aimed() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	var r: Reticle = Reticle.new()
	r.config = HUD
	_layer.add_child(r)
	r.set_process(false)
	r.attach(_w.body, _cam)
	r.advance(100.0)
	var spread: float = WeaponSim.hip_spread(MK4, _w.combat.config, _w.body.state, _w.body.horizontal_speed())
	var expected: float = tan(deg_to_rad(spread)) / tan(deg_to_rad(_cam.fov) * 0.5) * r.size.y * 0.5
	assert_near(r.gap_px, expected, 0.01)
	assert_near(r.opacity, 1.0, 1e-3)
	_w.tap(_held(0), PlayerInput.JUMP)
	_w.run(_held(0), 5)
	assert_eq(_w.body.state.mode, MovementState.Mode.AIR)
	r.advance(100.0)
	assert_true(r.gap_px > expected * 1.5, "airborne spread opens the lines")
	_w.settle()
	_w.run(_held(PlayerInput.ADS), 60)
	_frame()
	r.advance(100.0)
	assert_near(r.opacity, 0.0, 1e-3, "aimed: the sights take over")


func test_hit_markers_and_cues_on_the_confirming_tick_for_body_head_and_kill() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	var feet: Vector3 = Vector3(0, 0, -10)
	var target: Health = _w.add_dummy(feet)
	var marker: HitMarker = HitMarker.new()
	marker.config = HUD
	_layer.add_child(marker)
	marker.set_process(false)
	marker.attach(_w.combat)
	var audio: WeaponAudio = _audio()
	var expect: Array[Array] = [[HitZone.TORSO, HitMarker.Kind.BODY, AUDIO.hit_marker],
			[HitZone.HEAD, HitMarker.Kind.HEAD, AUDIO.hit_head], [HitZone.HEAD, HitMarker.Kind.KILL, AUDIO.hit_kill]]
	_w.raise_sights(CombatWorld.zone_point(feet, HitZone.TORSO))
	for e: Array in expect:
		var point: Vector3 = CombatWorld.zone_point(feet, e[0] as StringName)
		var hits: Array[DamageInfo] = []
		var count: Callable = func(info: DamageInfo) -> void: hits.append(info)
		target.damaged.connect(count)
		for i: int in 30:
			_w.body.simulate(_w.aim_input(point, PlayerInput.ADS | PlayerInput.FIRE))
			if not hits.is_empty():
				break
		target.damaged.disconnect(count)
		assert_eq(hits.size(), 1, "one hit on %s" % e[0])
		assert_eq(marker.kind, e[1] as HitMarker.Kind, "marker set on the confirming tick")
		assert_eq(audio.last_played, e[2] as AudioStream)
		assert_true(audio.is_playing(e[2] as AudioStream), "cue playing")
	assert_false(target.alive)


func test_damage_indicator_points_at_the_attacker_and_health_drops() -> void:
	await wait_physics_ticks(1)
	assert_near(DamageIndicator.screen_angle(Vector3.ZERO, 0.0, Vector3(0, 0, -5)), -PI * 0.5, 1e-5, "ahead: top")
	assert_near(absf(DamageIndicator.screen_angle(Vector3.ZERO, 0.0, Vector3(-5, 0, 0))), PI, 1e-5, "left")
	assert_near(DamageIndicator.screen_angle(Vector3.ZERO, 0.0, Vector3(5, 0, 0)), 0.0, 1e-5, "right")
	assert_near(DamageIndicator.screen_angle(Vector3.ZERO, 0.0, Vector3(0, 0, 5)), PI * 0.5, 1e-5, "behind")
	assert_near(DamageIndicator.screen_angle(Vector3.ZERO, PI * 0.5, Vector3(-5, 0, 0)), -PI * 0.5, 1e-5,
			"turned to face it: top")
	_rig([MK4])
	var indicator: DamageIndicator = DamageIndicator.new()
	indicator.config = HUD
	_layer.add_child(indicator)
	indicator.attach(_w.body, _health(), null)
	var bar: HealthBar = HealthBar.new()
	bar.config = HUD
	_layer.add_child(bar)
	bar.attach(_health())
	var audio: WeaponAudio = _audio()
	assert_eq(bar.text(), "100")
	var info: DamageInfo = DamageInfo.new()
	info.amount = 28.0
	info.source_position = Vector3(10, 1.6, 0)
	_health().apply_damage(info)
	assert_eq(indicator.sources.size(), 1)
	assert_eq(indicator.sources[0], info.source_position)
	assert_eq(bar.text(), "72")
	assert_true(audio.is_playing(AUDIO.damage_taken))
	_health().restore()
	assert_eq(indicator.sources.size(), 0, "a fresh life clears old indicators")


func test_weapon_status_shows_magazine_and_spare_rounds() -> void:
	await wait_physics_ticks(1)
	_rig([MK4, R700])
	var status: WeaponStatus = WeaponStatus.new()
	status.config = HUD
	_layer.add_child(status)
	status.attach(_w.combat)
	assert_eq(status.weapon_name(), MK4.display_name)
	assert_eq(status.ammo_text(), "%d / %d" % [MK4.mag_size, MK4.reserve_ammo])
	for i: int in 3:
		assert_not_null(_fire_one())
	assert_eq(status.ammo_text(), "%d / %d" % [MK4.mag_size - 3, MK4.reserve_ammo])
	assert_false(status.is_low())
	_w.combat.slot().ammo = floori(MK4.mag_size * HUD.ammo_low_fraction)
	assert_true(status.is_low(), "low magazine warns")


func test_impacts_leave_holes_puffs_sounds_and_tracers_per_surface() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	var fx: ImpactEffects = ImpactEffects.new()
	fx.config = FX
	_w.add_child(fx)
	fx.set_process(false)
	fx.view_model = _vm
	fx.watch(_w.combat, true)
	_w.add_panel(Vector3(0, 1.6, -6), Vector3(4, 4, 0.05), &"wood")
	_w.add_panel(Vector3(0, 1.6, -12), Vector3(4, 4, 0.4), &"concrete")
	_w.raise_sights(Vector3(0, 1.6, -12))
	var shot: ShotResult = _fire_one(PlayerInput.ADS)
	assert_not_null(shot)
	assert_eq(shot.hits.size(), 2, "through the wood into the concrete")
	assert_eq(fx.hole_count, 2, "a hole in each")
	for i: int in 2:
		var hole: Transform3D = fx.hole_transform(i)
		var hit: TraceHit = shot.hits[i]
		assert_near(hole.origin.distance_to(hit.position + hit.normal * FX.hole_lift), 0.0, 1e-4)
		assert_near(hole.basis.z.normalized().dot(hit.normal), 1.0, 1e-4, "hole faces out of the surface")
	assert_eq(fx.last_puff_color, FX.style_for(&"concrete").puff_color)
	assert_eq(fx.last_sound, FX.style_for(&"concrete").sound)
	assert_eq(fx.bursts[&"dust"].fired, 2, "dust at each surface")
	assert_eq(fx.bursts[&"impact_flash"].fired, 2, "and a glint")
	assert_eq(fx.bursts[&"debris"].fired, 2, "chips off wood and concrete")
	assert_eq(fx.bursts[&"debris"].last_color, FX.style_for(&"concrete").debris_color)
	assert_eq(fx.bursts[&"sparks"].fired, 0, "no sparks off wood or concrete")
	assert_eq(fx.tracer_count, 1)
	fx.advance(1.0)
	assert_eq(fx.tracer_count, 0, "tracers are gone once they reach the end")
	var feet: Vector3 = Vector3(3, 0, -8)
	_w.add_dummy(feet)
	_w.raise_sights(CombatWorld.zone_point(feet, HitZone.TORSO))
	var holes: int = fx.hole_count
	var body_shot: ShotResult = null
	for i: int in 30:
		var shots: Array[ShotResult] = []
		var record: Callable = func(s: ShotResult) -> void: shots.append(s)
		_w.combat.shot_fired.connect(record)
		_w.body.simulate(_w.aim_input(CombatWorld.zone_point(feet, HitZone.TORSO), PlayerInput.ADS | PlayerInput.FIRE))
		_w.combat.shot_fired.disconnect(record)
		if not shots.is_empty():
			body_shot = shots[0]
			break
	assert_not_null(body_shot)
	assert_eq(body_shot.damage.size(), 1)
	assert_eq(fx.hole_count, holes, "no holes in people")
	assert_eq(fx.last_puff_color, FX.flesh_style.puff_color)
	assert_eq(fx.bursts[&"body_mist"].fired, 1, "a spray out of the far side")
	assert_eq(fx.bursts[&"body_drops"].fired, 1)
	assert_eq(fx.last_sound, FX.flesh_style.sound, "and a thud")
	assert_eq(fx.bursts[&"debris"].fired, 2, "no chips off people")
	assert_eq(fx.bursts[&"impact_flash"].fired, 2, "no glint off people")


func test_shot_tail_bolt_and_dry_fire_sounds() -> void:
	await wait_physics_ticks(1)
	_rig([R700])
	var v: WeaponVisuals = VIEW_CONFIG.visuals_for(&"r700")
	var audio: WeaponAudio = _audio()
	assert_not_null(_fire_one())
	assert_true(audio.is_playing(v.shot_sound), "close shot")
	assert_true(audio.is_playing(AUDIO.shot_tail), "tail layer")
	audio.advance(v.bolt_delay - 0.05)
	assert_false(audio.is_playing(v.bolt_sound), "bolt waits")
	audio.advance(0.1)
	assert_true(audio.is_playing(v.bolt_sound), "then cycles")
	_w.run(_held(0), ceili(R700.fire_interval() * 60.0) + 1)
	_w.combat.slot().ammo = 0
	_w.combat.slot().reserve = 0
	_w.tap(_held(0), PlayerInput.FIRE)
	assert_true(audio.is_playing(v.dry_fire_sound), "empty and no spare rounds: click")


func test_other_shooters_are_heard_at_their_muzzle() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	var audio: WeaponAudio = _audio()
	var other: PlayerBody = CombatWorld.SOLDIER_SCENE.instantiate() as PlayerBody
	other.auto_simulate = false
	_w.add_child(other)
	other.teleport(Vector3(6, 0, 0), 0.0)
	other.combat.equip_now([H5])
	audio.watch_remote(other.combat)
	other.simulate(_held(PlayerInput.FIRE))
	assert_eq(audio.last_played, VIEW_CONFIG.visuals_for(&"h5").shot_sound)
	var playing: int = 0
	for child: Node in audio.get_children():
		var voice: AudioStreamPlayer3D = child as AudioStreamPlayer3D
		if voice != null and voice.playing:
			playing += 1
			assert_near(voice.global_position.distance_to(other.combat.eye_position()), 0.0, 1.0, "at the shooter")
	assert_eq(playing, 2, "close and distant layers")


func test_shots_and_damage_rumble_the_controller() -> void:
	await wait_physics_ticks(1)
	_rig([R700])
	var tracker: InputDeviceTracker = get_node(^"/root/ActiveInput") as InputDeviceTracker
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.device = 0
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	tracker.note_event(press)
	var settings: InputSettings = (load("res://data/input/input_settings.tres") as InputSettings).duplicate() as InputSettings
	var rumble: ControllerRumble = ControllerRumble.new()
	rumble.config = load("res://data/feedback/rumble.tres") as RumbleConfig
	_w.add_child(rumble)
	rumble.attach(_w.body, settings)
	rumble.attach_combat(_w.combat, _health(), VIEW_CONFIG)
	var s: float = settings.vibration_strength
	assert_not_null(_fire_one())
	var kick: Vector3 = VIEW_CONFIG.visuals_for(&"r700").shot_rumble
	assert_near(rumble.last_effect.y, kick.y * s, 1e-4, "the rifle's shot rumble")
	var info: DamageInfo = DamageInfo.new()
	info.amount = 10.0
	_health().apply_damage(info)
	assert_near(rumble.last_effect.x, rumble.config.hurt.x * s, 1e-4, "hurt rumble")
	Input.stop_joy_vibration(0)
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	tracker.note_event(key)


func test_metal_throws_sparks_and_headshots_spray_bigger() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	var fx: ImpactEffects = ImpactEffects.new()
	fx.config = FX
	_w.add_child(fx)
	fx.set_process(false)
	fx.watch(_w.combat, false)
	_w.add_panel(Vector3(0, 1.6, -8), Vector3(4, 4, 0.4), &"concrete")
	_w.add_panel(Vector3(0, 1.6, -6), Vector3(4, 4, 0.01), &"sheet_metal")
	_w.raise_sights(Vector3(0, 1.6, -8))
	assert_not_null(_fire_one(PlayerInput.ADS))
	assert_eq(fx.bursts[&"sparks"].fired, 1, "sparks off the metal")
	assert_eq(fx.bursts[&"sparks"].last_color, FX.sparks.color)
	var spark: CPUParticles3D = fx.bursts[&"sparks"].emitters[0]
	var launch: Vector3 = spark.global_basis * Vector3(0, 0, 1)
	assert_true(launch.z > 0.0, "thrown back off the face the bullet hit")
	var feet: Vector3 = Vector3(3, 0, -4)
	_w.add_dummy(feet)
	var head: Vector3 = CombatWorld.zone_point(feet, HitZone.HEAD)
	_w.raise_sights(head)
	for i: int in 30:
		_w.body.simulate(_w.aim_input(head, PlayerInput.ADS | PlayerInput.FIRE))
		if fx.bursts[&"body_mist"].fired > 0:
			break
	var mist: CPUParticles3D = fx.bursts[&"body_mist"].emitters[0]
	assert_eq(fx.bursts[&"body_mist"].fired, 1)
	assert_near(mist.scale_amount_min, FX.head_burst_scale, 1e-5, "headshots spray bigger")


func test_hit_markers_pop_on_every_hit_and_kills_spin_in() -> void:
	await wait_physics_ticks(1)
	var marker: HitMarker = HitMarker.new()
	marker.config = HUD
	add_child(marker)
	marker.set_process(false)
	var body: DamageInfo = DamageInfo.new()
	body.zone = HitZone.TORSO
	marker.show_hit(body)
	assert_near(marker.current_scale(), HUD.hit_pop_scale, 1e-5, "a hit lands big")
	assert_near(marker.current_spin(), 0.0, 1e-6, "body hits don't spin")
	marker._process(HUD.hit_pop_time * 0.5)
	assert_between(marker.current_scale(), 1.0, HUD.hit_pop_scale, "and settles")
	marker._process(HUD.hit_pop_time)
	assert_near(marker.current_scale(), 1.0, 1e-5)
	marker.show_hit(body)
	assert_near(marker.current_scale(), HUD.hit_pop_scale, 1e-5, "the next hit punches in again")
	var kill: DamageInfo = DamageInfo.new()
	kill.zone = HitZone.TORSO
	kill.killed = true
	marker.show_hit(kill)
	assert_near(marker.current_scale(), HUD.hit_pop_scale * HUD.kill_scale, 1e-5)
	assert_near(marker.current_spin(), deg_to_rad(HUD.kill_spin_deg), 1e-5, "a kill spins in")
	marker._process(HUD.hit_pop_time)
	assert_near(marker.current_scale(), HUD.kill_scale, 1e-5)
	assert_near(marker.current_spin(), 0.0, 1e-5)
	marker.free()


func test_bodies_flinch_away_from_the_shot_and_fall_away_from_the_shooter() -> void:
	var feet: Vector3 = Vector3.ZERO
	var head: Vector3 = Vector3(0, 1.65, 0)
	var r: HitReaction = HitReaction.new(FX)
	r.hit(Vector3(0, -0.1, -1), 28.0, false)
	r.advance(0.03)
	assert_true(r.push.z < -0.005, "pushed along the shot")
	assert_true((r.pose(feet) * head).z < head.z - 0.01, "rocks back")
	assert_near((r.pose(feet) * feet).distance_to(r.push), 0.0, 1e-4, "the feet only move with the push")
	var torso_peak: float = _peak_lean(r, 1.0)
	assert_true(r.push.length() < 1e-3 and r.lean.length() < 1e-3, "springs back")
	r.hit(Vector3(0, 0, -1), 28.0, true)
	assert_true(_peak_lean(r, 1.0) > torso_peak * 1.2, "headshots rock the head further")
	for i: int in 20:
		r.hit(Vector3(1, 0, 0), 100.0, true)
		r.advance(1.0 / 60.0)
	assert_true(r.push.length() <= FX.flinch_max_push + 1e-6, "a burst never moves it far from its hit zones")
	assert_true(rad_to_deg(r.lean.length()) <= FX.flinch_max_lean_deg + 1e-4)
	assert_true(1.65 * sin(deg_to_rad(FX.flinch_max_lean_deg)) + FX.flinch_max_push < 0.15,
			"the head never moves more than 15 cm from its hit zone")
	r.advance(2.0)
	r.kill(Vector3(1, 0, 0))
	r.advance(FX.fall_time * 0.5)
	assert_between(r.topple(), 0.2, 0.3, "starts slowly, like a fall")
	r.advance(FX.fall_time * 0.5)
	var down: Vector3 = r.pose(feet) * head
	assert_true(down.x > 1.5 and down.y < 0.3, "on the ground, away from the shooter: %s" % down)
	r.advance(FX.fall_bounce_time * 0.5)
	assert_true(r.topple() < 1.0 - FX.fall_bounce * 0.3, "bounces as it lands")
	r.advance(FX.fall_bounce_time)
	assert_near(r.topple(), 1.0, 1e-5, "then lies still")
	r.revive()
	r.advance(FX.fall_time)
	assert_near((r.pose(feet) * head).distance_to(head), 0.0, 1e-3, "a fresh life stands up")


## Largest lean (degrees) over `seconds`, stepping a 60 Hz frame at a time.
func _peak_lean(r: HitReaction, seconds: float) -> float:
	var peak: float = 0.0
	for i: int in int(seconds * 60.0):
		r.advance(1.0 / 60.0)
		peak = maxf(peak, rad_to_deg(r.lean.length()))
	return peak


func test_the_weapon_swings_up_on_an_arc_and_seats_with_a_settle() -> void:
	await wait_physics_ticks(1)
	_rig([MK4])
	var audio: WeaponAudio = _audio()
	var v: WeaponVisuals = VIEW_CONFIG.visuals_for(MK4.id)
	var ticks: int = ceili(MK4.ads_time * 60.0 - 1e-6)
	var straight: Vector3 = Vector3.ZERO
	var seen_arc: float = 0.0
	for i: int in ticks - 1:
		_w.body.simulate(_held(PlayerInput.ADS))
		audio.advance(FRAME)
		_frame()
		var a: float = smoothstep(0.0, 1.0, _w.combat.state.aim)
		var sight: Node3D = _vm.model().get_node(^"Sight") as Node3D
		straight = v.hip_position.lerp(Vector3(0, 0, -v.ads_eye_distance) - sight.position, a)
		seen_arc = maxf(seen_arc, (_vm.model().position - straight).length())
		if i == 0:
			assert_true(audio.is_playing(AUDIO.ads_in), "the aim-in sound starts with the move")
	assert_true(seen_arc > VIEW_CONFIG.ads_arc_position.length() * 0.5, "off the straight line mid-way: an arc")
	assert_eq(_vm.settles, 0, "not seated yet")
	var fov_before: float = _cam.fov
	_w.body.simulate(_held(PlayerInput.ADS))
	_frame()
	assert_near(_w.combat.state.aim, 1.0, 1e-6)
	assert_eq(_vm.settles, 1, "the sights seat once")
	assert_true(_cam.zoom_punch > 0.0, "the lens snaps in")
	var hip_v: float = CAMERA_CONFIG.vertical_fov_deg(CAMERA_CONFIG.fov_16_9_deg)
	var zoomed: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(hip_v) * 0.5) / MK4.ads_zoom))
	assert_true(_cam.fov < zoomed and _cam.fov < fov_before, "a touch past the weapon's zoom")
	_frame(3)
	var sight_now: Node3D = _vm.model().get_node(^"Sight") as Node3D
	var seated: Vector3 = Vector3(0, 0, -v.ads_eye_distance) - sight_now.position
	assert_true((_vm.model().position - seated).length() > 1e-3, "the settle moves the weapon")
	_frame(90)
	assert_near((_vm.model().position - seated).length(), 0.0, 1e-4, "then it rests exactly on the sights")
	assert_near(_cam.fov, zoomed, 0.01, "and the zoom eases back to the weapon's")
	for i: int in 30:
		_w.body.simulate(_held(PlayerInput.ADS))
		audio.advance(FRAME)
		_frame()
	assert_eq(_vm.settles, 1, "holding aim does not settle again")
	_w.body.simulate(_held(0))
	audio.advance(FRAME)
	assert_true(audio.is_playing(AUDIO.ads_out), "letting go plays the aim-out sound")


func test_the_scope_dims_and_opens_as_the_rifle_meets_the_eye() -> void:
	await wait_physics_ticks(1)
	_rig([R700])
	var v: WeaponVisuals = VIEW_CONFIG.visuals_for(&"r700")
	var scope: ScopeOverlay = ScopeOverlay.new()
	scope.config = HUD
	_layer.add_child(scope)
	scope.set_process(false)
	scope.attach(_vm)
	while _w.combat.state.aim <= v.scope_from_aim:
		_w.body.simulate(_held(PlayerInput.ADS))
	_frame()
	assert_true(_vm.scoped)
	assert_between(scope.amount(), 0.0, 0.25, "just switched to the scope")
	assert_true(scope.blink() > HUD.scope_blink_alpha * 0.6, "dark as the rifle meets the eye")
	assert_true(scope.opening() < 0.9, "the lens is still opening")
	_w.run(_held(PlayerInput.ADS), 60)
	_frame()
	assert_near(scope.amount(), 1.0, 1e-6)
	assert_near(scope.blink(), 0.0, 1e-6, "clear once in")
	assert_near(scope.opening(), 1.0, 1e-6, "fully open")
