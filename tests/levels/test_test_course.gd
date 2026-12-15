extends TestCase
## The Milestone 1 test course: loads with the player on the start mark, stays inside
## the render budgets by construction, its stations match the movement limits they
## are labelled with, and its options menu works with keys, pad and touch.

const COURSE: String = "res://src/levels/test_course/test_course.tscn"

var _course: TestCourse
var _player: LocalPlayer
var _body: PlayerBody
var _options: GameMenu


func before_each() -> void:
	_course = (load(COURSE) as PackedScene).instantiate() as TestCourse
	add_child(_course)
	_player = _course.player
	_body = _player.body
	_options = _course.options
	_body.auto_simulate = false
	await wait_physics_ticks(1)


func after_each() -> void:
	_course.free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	(get_node(^"/root/ActiveInput") as InputDeviceTracker).note_event(key)


func _run(input: PlayerInput, ticks: int) -> void:
	for i: int in ticks:
		_body.simulate(input)


func _run_until(input: PlayerInput, predicate: Callable, limit: int) -> int:
	for i: int in limit:
		_body.simulate(input)
		if predicate.call(_body):
			return i + 1
	return -1


func _place(pos: Vector3) -> void:
	_body.teleport(pos, 0.0)
	_run_until(MovementWorld.input(Vector2.ZERO), func(b: PlayerBody) -> bool:
		return b.state.mode == MovementState.Mode.GROUND, 240)


func test_menu_leads_to_the_firing_range() -> void:
	await wait_physics_ticks(1)
	_options.open()
	var b: Button = _options.button(&"range")
	assert_eq(b.text, "Go to the firing range")
	assert_true(ResourceLoader.exists(TestCourse.RANGE_SCENE))
	_options.close()


func test_player_starts_on_the_start_mark_on_the_ground() -> void:
	await wait_physics_ticks(1)
	_run(MovementWorld.input(Vector2.ZERO), 5)
	assert_eq(_body.state.mode, MovementState.Mode.GROUND)
	assert_near(_body.global_position.distance_to(TestCourse.SPAWN_POSITION), 0.0, 0.01)
	assert_true(_player.camera.current, "the player's camera is the view")


func test_geometry_is_merged_into_one_mesh_per_material() -> void:
	await wait_physics_ticks(1)
	var meshes: Array[Node] = _course.geometry.find_children("*", "MeshInstance3D", true, false)
	var materials: Dictionary[Material, bool] = {}
	for mesh: Node in meshes:
		materials[(mesh as MeshInstance3D).mesh.surface_get_material(0)] = true
	assert_eq(materials.size(), meshes.size(), "one draw per material used (plus shadow passes)")
	assert_true(meshes.size() <= CourseBuilder.Mat.size())
	var lights: Array[Node] = _course.find_children("*", "Light3D", true, false)
	var shadowed: int = 0
	for light: Node in lights:
		if (light as Light3D).shadow_enabled:
			shadowed += 1
	assert_eq(shadowed, 1, "one shadow-casting light (SPEC §2 budget)")
	var labels: Array[Node] = _course.geometry.find_children("*", "Label3D", true, false)
	assert_true(labels.size() <= 30, "%d labels" % labels.size())
	var tris: int = 0
	for mesh: Node in meshes:
		var mi: MeshInstance3D = mesh as MeshInstance3D
		tris += mi.mesh.surface_get_array_len(0) / 3
	assert_true(tris < 10000, "%d triangles" % tris)


func test_speed_lane_runs_straight_and_flat_for_40_m() -> void:
	await wait_physics_ticks(1)
	var sprint: PlayerInput = MovementWorld.input(Vector2(0, 1), PlayerInput.SPRINT)
	var ticks: int = _run_until(sprint, func(b: PlayerBody) -> bool:
		return b.global_position.z < TestCourse.SPAWN_POSITION.z - 40.0, 600)
	assert_true(ticks > 0, "reached the 40 m mark")
	assert_eq(_body.state.mode, MovementState.Mode.GROUND)
	assert_near(_body.global_position.x, TestCourse.SPAWN_POSITION.x, 0.01, "nothing in the lane")
	var expected: float = 40.0 / _body.config.sprint_speed * 60.0
	assert_near(float(ticks), expected, 8.0, "40 m at sprint speed")


## True if a player collider of `height` fits with its feet at `feet`.
func _fits(feet: Vector3, height: float) -> bool:
	var probe: CylinderShape3D = CylinderShape3D.new()
	probe.radius = _body.config.capsule_radius
	probe.height = height
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (height * 0.5 + 0.01))
	query.collision_mask = _body.collision_mask
	query.exclude = [_body.get_rid()]
	return _course.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func test_tunnels_fit_the_stances_they_are_labelled_for() -> void:
	await wait_physics_ticks(1)
	var crouch_tunnel: Vector3 = Vector3(-7.0, 0.0, -25.0)
	var slide_gap: Vector3 = Vector3(-13.0, 0.0, -23.25)
	var cfg: MovementConfig = _body.config
	assert_false(_fits(crouch_tunnel, cfg.stand_height), "cannot stand in the crouch tunnel")
	assert_true(_fits(crouch_tunnel, cfg.crouch_height), "can crouch in it")
	assert_false(_fits(slide_gap, cfg.crouch_height), "cannot crouch under the slide gap")
	assert_true(_fits(slide_gap, cfg.slide_height), "a slide fits")


func test_slide_carries_through_the_slide_gap() -> void:
	await wait_physics_ticks(1)
	_place(Vector3(-13.0, 0.0, -14.0))
	var sprint: PlayerInput = MovementWorld.input(Vector2(0, 1), PlayerInput.SPRINT)
	_run_until(sprint, func(b: PlayerBody) -> bool: return b.global_position.z < -19.0, 240)
	_body.simulate(MovementWorld.input(Vector2(0, 1), PlayerInput.SPRINT | PlayerInput.CROUCH))
	assert_eq(_body.state.mode, MovementState.Mode.SLIDE)
	var ticks: int = _run_until(sprint, func(b: PlayerBody) -> bool: return b.global_position.z < -24.6, 120)
	assert_true(ticks > 0, "came out the far side of the 2.5 m gap (z %.2f)" % _body.global_position.z)


## Each gap is crossed by the move its label names, jumping as the feet reach the edge.
func test_jump_gaps_are_crossable_as_labelled() -> void:
	await wait_physics_ticks(1)
	var held: Array[int] = [0, PlayerInput.SPRINT, PlayerInput.SPRINT]
	for i: int in TestCourse.JUMP_GAPS.size():
		var x: float = 6.0 + i * 5.0
		_place(Vector3(x, 1.0, -20.5))
		var run: PlayerInput = MovementWorld.input(Vector2(0, 1), held[i])
		_run(run, 3)
		if i == 2:
			_body.simulate(MovementWorld.input(Vector2(0, 1), PlayerInput.SPRINT | PlayerInput.TACTICAL_SPRINT))
			assert_eq(_body.state.sprint, MovementState.Sprint.TACTICAL)
		var edge: float = -25.0
		_run_until(run, func(b: PlayerBody) -> bool: return b.global_position.z < edge, 240)
		_body.simulate(MovementWorld.input(Vector2(0, 1), held[i] | PlayerInput.JUMP))
		assert_eq(_body.state.mode, MovementState.Mode.AIR, "took off")
		var landed: int = _run_until(run, func(b: PlayerBody) -> bool:
			return b.state.mode == MovementState.Mode.GROUND, 120)
		assert_true(landed > 0, "landed after the %.1f m gap" % TestCourse.JUMP_GAPS[i])
		assert_near(_body.global_position.y, 1.0, 0.02, "%.1f m gap: on the far platform, not in the gap (z %.2f)"
				% [TestCourse.JUMP_GAPS[i], _body.global_position.z])


func test_options_open_with_tab_and_start_and_close_with_cancel() -> void:
	await wait_physics_ticks(1)
	var tab: InputEventKey = InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	await wait_frames(2)
	assert_true(_options.is_open(), "Tab opens")
	assert_true(_options.button(&"weapon_1").has_focus(), "focus starts on the first option (controller navigation)")
	var start: InputEventJoypadButton = InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	Input.parse_input_event(start)
	await wait_frames(2)
	assert_false(_options.is_open(), "Start closes")
	Input.parse_input_event(start.duplicate() as InputEvent)
	await wait_frames(2)
	assert_true(_options.is_open(), "Start opens")
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await wait_frames(2)
	assert_false(_options.is_open(), "ui_cancel closes")


func test_options_change_weapons_and_open_settings() -> void:
	await wait_physics_ticks(1)
	_options.open()
	var combat: PlayerCombat = _player.combat
	var before: Array[WeaponConfig] = combat.loadout.duplicate()
	_options.button(&"weapon_1").pressed.emit()
	assert_eq(combat.loadout, before, "changes wait for the next tick")
	_body.simulate(MovementWorld.input(Vector2.ZERO))
	assert_ne(combat.loadout[0], before[0], "weapon 1 changed on the next tick")
	assert_eq(combat.loadout[1], before[1])
	assert_true(_options.button(&"weapon_1").text.contains(combat.loadout[0].display_name),
			_options.button(&"weapon_1").text)
	assert_eq(_body.state.weapon_class, combat.loadout[0].weapon_class, "ADS speed follows the weapon in hand")
	for i: int in _player.weapon_choices.size() * 2:
		_options.button(&"weapon_2").pressed.emit()
		_body.simulate(MovementWorld.input(Vector2.ZERO))
		assert_ne(combat.loadout[0], combat.loadout[1], "the two slots never hold the same weapon")
	_options.button(&"settings").pressed.emit()
	assert_true(_options.settings_menu.visible, "settings open")
	assert_true(_options.is_open())
	assert_true(_player.input.suspended, "player input stays suspended in settings")
	_options.settings_menu.close()
	assert_true(_options.button(&"settings").has_focus(), "back on the menu, on Settings")
	_options.close()


func test_open_menu_holds_the_player_still() -> void:
	var w: InputEventKey = InputEventKey.new()
	w.physical_keycode = KEY_W
	w.pressed = true
	_player.input.handle_event(w)
	assert_eq(_player.input.build_command(1).move, Vector2(0, 1), "W walks")
	_options.open()
	assert_eq(_player.input.build_command(2).move, Vector2.ZERO, "menu open: W no longer held")
	_player.input.handle_event(w.duplicate() as InputEvent)
	var cmd: PlayerInput = _player.input.build_command(3)
	assert_eq(cmd.move, Vector2.ZERO, "keys go to the menu")
	assert_eq(cmd.buttons, 0)
	_options.close()
	assert_false(_player.input.suspended)
	assert_eq(_player.input.build_command(4).move, Vector2.ZERO, "a key held across the menu needs a new press")


func test_back_to_start_moves_the_player_on_the_next_tick() -> void:
	await wait_physics_ticks(1)
	_place(Vector3(10.0, 0.0, -15.0))
	_options.open()
	_options.button(&"reset").pressed.emit()
	assert_false(_options.is_open(), "menu closes")
	assert_near(_body.global_position.z, -15.0, 0.01, "not moved outside a tick")
	await wait_physics_ticks(2)
	assert_near(_body.global_position.distance_to(TestCourse.SPAWN_POSITION), 0.0, 0.05)
	assert_near(_player.input.yaw, TestCourse.SPAWN_YAW, 0.0001)


func test_menu_button_is_a_touch_target_and_blocks_touch_look() -> void:
	await wait_physics_ticks(1)
	var menu: Button = _options.find_children("*", "Button", true, false)[0] as Button
	assert_true(menu.is_in_group(&"touch_blockers"))
	menu.pressed.emit()
	assert_true(_options.is_open())
	assert_eq(menu.focus_mode, Control.FOCUS_NONE, "a tap does not steal controller focus")
