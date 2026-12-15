extends TestCase
## The Milestone 2 firing range: it is the main scene; its dummies sit either side
## of every damage drop-off; a kill measured there matches the TTK table; cover
## panels behave as their surfaces; the muzzle-check wall stops hip fire but not
## aimed fire; killed targets stand up again; the mover moves at its speed; return
## fire hurts the player, shows where it came from and leaves the choice to go back
## to the player; auto-fire's crosshair test sees only living targets in the open.

const RANGE: String = "res://src/levels/firing_range/firing_range.tscn"

var _range: FiringRange
var _player: LocalPlayer
var _body: PlayerBody


func before_each() -> void:
	_range = (load(RANGE) as PackedScene).instantiate() as FiringRange
	add_child(_range)
	_player = _range.player
	_body = _player.body
	_body.auto_simulate = false
	_range.sentry.auto_simulate = false
	await wait_physics_ticks(1)
	_settle()


func after_each() -> void:
	_range.free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _settle() -> void:
	for i: int in 240:
		_body.simulate(MovementWorld.input(Vector2.ZERO))
		if _body.state.mode == MovementState.Mode.GROUND:
			return


## Input that puts the next shot's sight on `point` (cancelling recoil and sway).
func _aim(point: Vector3, buttons: int) -> PlayerInput:
	var combat: PlayerCombat = _player.combat
	var d: Vector3 = (point - combat.eye_position()).normalized()
	var off: Vector2 = combat.aim_offset()
	var cmd: PlayerInput = PlayerInput.new()
	cmd.yaw = atan2(-d.x, -d.z) + deg_to_rad(off.x)
	cmd.pitch = asin(d.y) - deg_to_rad(off.y)
	cmd.buttons = buttons
	return cmd


## Raises the sights on `point` (unless `aimed` is false), then fires (a fresh press
## each other tick for semi and bolt weapons) until `done` (called with the shots so
## far) returns true or `limit` ticks pass. Returns the shots fired.
func _shoot_until(point: Vector3, done: Callable, limit: int = 600, aimed: bool = true) -> Array[ShotResult]:
	var shots: Array[ShotResult] = []
	var record: Callable = func(s: ShotResult) -> void: shots.append(s)
	_player.combat.shot_fired.connect(record)
	var ads: int = PlayerInput.ADS if aimed else 0
	var raise: int = 240
	while aimed and _player.combat.state.aim < 1.0 and raise > 0:
		_body.simulate(_aim(point, ads))
		raise -= 1
	var auto: bool = _player.combat.weapon().fire_mode == WeaponConfig.FireMode.AUTO
	for i: int in limit:
		var trigger: int = PlayerInput.FIRE if auto or i % 2 == 0 else 0
		_body.simulate(_aim(point, ads | trigger))
		if done.call(shots):
			break
	_player.combat.shot_fired.disconnect(record)
	return shots


func _one_shot(shots: Array[ShotResult]) -> bool:
	return shots.size() >= 1


## Lets go of the trigger and lowers the sights for a moment.
func _release(point: Vector3) -> void:
	for i: int in 30:
		_body.simulate(_aim(point, 0))


func _lane_target(distance: float) -> RangeTarget:
	var i: int = FiringRange.LANE_DISTANCES.find(distance)
	return _range.targets[i]


func test_is_the_main_scene() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), RANGE)


func test_dummies_sit_either_side_of_every_damage_drop() -> void:
	var lane: Array[float] = []
	for t: RangeTarget in _range.targets.slice(0, FiringRange.LANE_DISTANCES.size()):
		lane.append(-t.origin.z)
	assert_eq(lane, FiringRange.LANE_DISTANCES)
	for w: WeaponConfig in _player.weapon_choices:
		for b: int in range(1, w.range_starts.size()):
			var edge: float = w.range_starts[b]
			var before: bool = lane.any(func(d: float) -> bool: return d < edge - 1.0)
			var after: bool = lane.any(func(d: float) -> bool: return d > edge + 1.0)
			assert_true(before and after, "%s drop at %.0f m" % [w.id, edge])


func test_a_measured_kill_matches_the_ttk_table() -> void:
	await wait_physics_ticks(1)
	var target: RangeTarget = _lane_target(10.0)
	var point: Vector3 = CombatWorld.zone_point(target.global_position, HitZone.TORSO)
	_shoot_until(point, func(_s: Array[ShotResult]) -> bool: return not target.health.alive)
	assert_false(target.health.alive)
	var r: TtkMeter.Reading = _range.meter.last
	assert_not_null(r)
	assert_eq(r.weapon, _player.combat.weapon())
	assert_eq(r.single_zone(), HitZone.TORSO)
	assert_eq(r.shots, r.hits, "every shot hit")
	var row: TtkTable.Row = r.row(HitZone.TORSO)
	assert_eq(r.hits, row.shots)
	assert_eq(r.ticks, row.ticks, "within one tick of the table: on the table's tick")
	assert_true(_range.readout.text().contains("matches the table"), _range.readout.text())


func test_cover_panels_behave_as_their_surfaces() -> void:
	await wait_physics_ticks(1)
	var cover: CombatConfig = _player.combat.config
	for i: int in FiringRange.COVER_X.size():
		var surface: SurfaceConfig = cover.surface(FiringRange.COVER_SURFACES[i])
		var target: RangeTarget = _range.targets[FiringRange.LANE_DISTANCES.size() + i]
		var point: Vector3 = CombatWorld.zone_point(target.global_position, HitZone.TORSO)
		var hits: Array[DamageInfo] = []
		var record: Callable = func(info: DamageInfo) -> void: hits.append(info)
		target.health.damaged.connect(record)
		var shots: Array[ShotResult] = _shoot_until(point, _one_shot, 60)
		target.health.damaged.disconnect(record)
		assert_eq(shots.size(), 1, "one shot at the %s dummy" % surface.id)
		var hit: TraceHit = shots[0].hits[0]
		assert_eq(hit.surface, surface.id, "the shot meets the panel first")
		if surface.penetrable:
			assert_eq(hits.size(), 1, "%s lets the bullet through" % surface.id)
			var w: WeaponConfig = _player.combat.weapon()
			var full: float = w.damage_at(hits[0].distance) * w.zone_multiplier(HitZone.TORSO)
			assert_near(hits[0].amount, full * surface.damage_multiplier, 1e-4)
		else:
			assert_eq(hits.size(), 0, "%s stops the bullet" % surface.id)
		_release(point)
		_range.reset_targets()


func test_muzzle_wall_stops_hip_fire_but_not_aimed_fire() -> void:
	await wait_physics_ticks(1)
	_body.teleport(Vector3(FiringRange.MUZZLE_WALL_X, 0, FiringRange.MUZZLE_MARK_Z), 0.0)
	_settle()
	var target: RangeTarget = _range.targets[FiringRange.LANE_DISTANCES.size() + FiringRange.COVER_X.size()]
	var point: Vector3 = CombatWorld.zone_point(target.global_position, HitZone.TORSO)
	var eye: Vector3 = _player.combat.eye_position()
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, point, PhysicsLayers.WORLD)
	assert_true(_body.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "the eye sees the target")
	var hip: Array[ShotResult] = _shoot_until(point, _one_shot, 60, false)
	assert_eq(hip.size(), 1)
	assert_true(hip[0].muzzle_blocked, "hip-fired muzzle is below the wall top")
	assert_true(target.health.alive)
	_release(point)
	var aimed: Array[ShotResult] = _shoot_until(point, _one_shot, 60)
	assert_eq(aimed.size(), 1)
	assert_false(aimed[0].muzzle_blocked, "aimed muzzle clears it")
	assert_eq(aimed[0].damage.size(), 1)


func test_killed_targets_stand_up_again_after_the_reset_time() -> void:
	await wait_physics_ticks(1)
	var target: RangeTarget = _lane_target(5.0)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 1000.0
	target.health.apply_damage(info)
	assert_false(target.health.alive)
	assert_false(target.hitboxes.is_active(), "a downed target stops no bullets")
	await wait_physics_ticks(ceili(_range.config.target_reset_time * 60.0) - 5)
	assert_false(target.health.alive, "still down")
	await wait_physics_ticks(8)
	assert_true(target.health.alive, "up again")
	assert_true(target.hitboxes.is_active())
	assert_near(target.health.current, target.health.config.max_health, 1e-6)


func test_moving_target_moves_at_its_speed() -> void:
	await wait_physics_ticks(1)
	var start: Vector3 = _range.mover.position
	await wait_physics_ticks(30)
	var moved: float = _range.mover.position.distance_to(start)
	assert_near(moved, _range.config.mover_speed * 30.0 / 60.0, _range.config.mover_speed / 60.0 * 2.0)


func test_return_fire_hurts_shows_its_direction_and_leaves_going_back_to_the_player() -> void:
	await wait_physics_ticks(1)
	_range.sentry_input.enabled = true
	var sentry: PlayerBody = _range.sentry
	var dropped: bool = false
	for i: int in 3600:
		sentry.simulate(_range.sentry_input.input_for_tick(i))
		if not dropped and _player.health.current < _player.health.config.max_health:
			dropped = true
			assert_eq(_player.damage_indicator.sources.size(), 1)
			assert_near(_player.damage_indicator.sources[0].distance_to(sentry.combat.eye_position()), 0.0, 0.01,
					"the indicator points at the sentry")
		if not _player.health.alive:
			break
	assert_true(dropped, "the sentry hits")
	assert_false(_player.health.alive, "and keeps firing until the player is down")
	assert_true(_range.options.is_open(), "the menu opens on Back to start")
	assert_true(_range.options.button(&"reset").has_focus())
	var still: Vector3 = _body.global_position
	_body.simulate(MovementWorld.input(Vector2(0, 1), PlayerInput.FIRE))
	assert_near(_body.global_position.distance_to(still), 0.0, 1e-3, "the dead do not move")
	_range.options.button(&"reset").pressed.emit()
	await wait_physics_ticks(2)
	assert_true(_player.health.alive, "back to start restores the player")
	_range.sentry_input.enabled = false


func test_reset_targets_restores_targets_sentry_and_clears_holes() -> void:
	await wait_physics_ticks(1)
	var target: RangeTarget = _lane_target(10.0)
	var point: Vector3 = CombatWorld.zone_point(target.global_position, HitZone.TORSO)
	_shoot_until(point, _one_shot)
	assert_true(target.health.current < target.health.config.max_health, "the target is hurt")
	_release(point)
	_shoot_until(Vector3(0, 0, -6), _one_shot)
	assert_true(_player.effects.hole_count > 0, "the floor has a hole")
	var lethal: DamageInfo = DamageInfo.new()
	lethal.amount = 1000.0
	_range.sentry.health.apply_damage(lethal)
	_range.options.open()
	_range.options.button(&"reset_targets").pressed.emit()
	assert_near(target.health.current, target.health.config.max_health, 1e-6)
	assert_true(_range.sentry.health.alive)
	assert_eq(_player.effects.hole_count, 0)
	_range.options.close()


func test_auto_fire_sees_only_living_targets_in_the_open() -> void:
	await wait_physics_ticks(1)
	var target: RangeTarget = _lane_target(20.0)
	var point: Vector3 = CombatWorld.zone_point(target.global_position, HitZone.TORSO)
	_body.simulate(_aim(point, 0))
	_player.input.set_view(_body.state.yaw, _body.state.pitch)
	_player.camera.advance(0.0, 1.0)
	assert_true(_player.enemy_under_crosshair(), "living dummy in the open")
	var lethal: DamageInfo = DamageInfo.new()
	lethal.amount = 1000.0
	target.health.apply_damage(lethal)
	assert_false(_player.enemy_under_crosshair(), "not a downed one")
	var behind_concrete: RangeTarget = _range.targets[FiringRange.LANE_DISTANCES.size() + 2]
	var hidden: Vector3 = CombatWorld.zone_point(behind_concrete.global_position, HitZone.TORSO)
	_body.simulate(_aim(hidden, 0))
	_player.input.set_view(_body.state.yaw, _body.state.pitch)
	_player.camera.advance(0.0, 1.0)
	assert_false(_player.enemy_under_crosshair(), "not one behind cover")


func test_range_geometry_stays_inside_the_render_budget() -> void:
	await wait_physics_ticks(1)
	var meshes: Array[Node] = _range.find_children("*", "MeshInstance3D", true, false)
	var materials: Dictionary[Material, bool] = {}
	var tris: int = 0
	var merged: int = 0
	for node: Node in meshes:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null or mi.mesh is not ArrayMesh:
			continue
		var mesh: ArrayMesh = mi.mesh as ArrayMesh
		for s: int in mesh.get_surface_count():
			var indexed: int = mesh.surface_get_array_index_len(s)
			tris += (indexed if indexed > 0 else mesh.surface_get_array_len(s)) / 3
		if _range.geometry.is_ancestor_of(mi) and mi.get_parent() == _range.geometry:
			merged += 1
			materials[mesh.surface_get_material(0)] = true
	assert_eq(materials.size(), merged, "level geometry: one mesh per material used")
	assert_true(tris < 30000, "%d triangles in level meshes and dummies (budget 300k with players)" % tris)
	var shadowed: int = 0
	for light: Node in _range.find_children("*", "Light3D", true, false):
		if (light as Light3D).shadow_enabled:
			shadowed += 1
	assert_eq(shadowed, 1, "one shadow-casting light (SPEC §2 budget)")
	var labels: Array[Node] = _range.geometry.find_children("*", "Label3D", true, false)
	assert_true(labels.size() <= 20, "%d labels" % labels.size())


func test_readout_judges_a_kill_against_the_table_within_one_tick() -> void:
	await wait_physics_ticks(1)
	var w: WeaponConfig = _player.combat.weapon()
	var r: TtkMeter.Reading = TtkMeter.Reading.new()
	r.weapon = w
	r.distance = 10.0
	r.table = _range.meter.table_rows(w, r.distance)
	var row: TtkTable.Row = r.row(HitZone.TORSO)
	r.shots = row.shots
	r.hits = row.shots
	r.zone_hits = {HitZone.TORSO: row.shots}
	var cases: Dictionary[int, String] = {0: "matches the table", -1: "within one tick", 1: "off by 1 ticks"}
	for delta: int in cases:
		r.ticks = row.ticks + delta
		_range.meter.last = r
		_range.readout.refresh()
		assert_true(_range.readout.text().contains(cases[delta]), _range.readout.text())
	r.zone_hits = {HitZone.TORSO: row.shots - 1, HitZone.HEAD: 1}
	_range.readout.refresh()
	assert_true(_range.readout.text().contains("mixed zones"), "a mix is not compared with one row")
	assert_true(_range.readout.text().contains("%s: shots to kill" % w.display_name), "the table for the gun in hand")


func test_the_readout_draws_under_the_menus() -> void:
	assert_eq(_range.readout.get_parent(), _range.options.get_parent())
	assert_true(_range.readout.get_index() < _range.options.get_index(), "menus cover the readout")


func test_readout_keeps_clear_of_the_debug_overlay_and_the_controls_help() -> void:
	await wait_physics_ticks(1)
	var was_visible: bool = DebugOverlay.is_overlay_visible()
	DebugOverlay.set_overlay_visible(true)
	_range.readout.place()
	var overlay: Rect2 = DebugOverlay.panel_rect()
	var shown: Rect2 = _range.readout.get_rect()
	assert_true(overlay.has_area())
	assert_false(shown.intersects(overlay), "beside or under the overlay, not on it")
	if shown.position.y < overlay.end.y:
		assert_false(shown.intersects(_player.controls_help.get_global_rect()), "beside it only if there is room")
	else:
		assert_near(shown.position.x, overlay.position.x, 1.0, "no room beside it: under it")
	DebugOverlay.set_overlay_visible(false)
	_range.readout.place()
	var view: Rect2 = get_viewport().get_visible_rect()
	if _range.readout.size.x < view.size.x - 2.0 * TtkReadout.MARGIN:
		assert_near(_range.readout.get_rect().get_center().x, view.get_center().x, 1.0, "centred without it")
	else:
		assert_near(_range.readout.position.x, TtkReadout.MARGIN, 1.0, "wider than the window: from the left")
	DebugOverlay.set_overlay_visible(was_visible)
