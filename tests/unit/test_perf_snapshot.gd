extends TestCase

var _budget: PerfBudget


func before_all() -> void:
	_budget = load("res://data/debug/perf_budget.tres") as PerfBudget


func _healthy() -> PerfSnapshot:
	var s: PerfSnapshot = PerfSnapshot.new()
	s.avg_fps = 60.0
	s.avg_frame_ms = 16.7
	s.max_frame_ms = 18.0
	s.low_1pct_fps = 58.0
	s.physics_hz_target = 60
	s.physics_hz_measured = 60.0
	s.physics_interpolation = true
	s.draw_calls = 120
	s.primitives = 150000
	s.shadow_lights = 1
	s.renderer = "mobile"
	s.driver = "vulkan"
	s.adapter = "Test GPU"
	s.net_role = "offline"
	s.build = "Test 0.0.1"
	return s


func test_healthy_snapshot_has_no_warning_colour() -> void:
	var text: String = _healthy().to_bbcode(_budget, {})
	assert_false(text.contains(PerfSnapshot.COLOR_OVER), "nothing should be flagged")
	assert_has(text, "draw 120/200")
	assert_has(text, "tris 150.0k/300.0k")
	assert_has(text, "shadow lights 1/1")
	assert_has(text, "tick 60.0/60 Hz")
	assert_has(text, "net offline")


func test_over_budget_values_are_flagged() -> void:
	var s: PerfSnapshot = _healthy()
	s.draw_calls = 250
	var text: String = s.to_bbcode(_budget, {})
	assert_has(text, "[color=%s]draw 250/200[/color]" % PerfSnapshot.COLOR_OVER)
	s = _healthy()
	s.primitives = 450000
	assert_has(s.to_bbcode(_budget, {}), "[color=%s]tris 450.0k/300.0k[/color]" % PerfSnapshot.COLOR_OVER)
	s = _healthy()
	s.shadow_lights = 2
	assert_has(s.to_bbcode(_budget, {}), "[color=%s]shadow lights 2/1[/color]" % PerfSnapshot.COLOR_OVER)


func test_low_fps_hitches_and_tick_drift_are_flagged() -> void:
	var s: PerfSnapshot = _healthy()
	s.avg_fps = 45.0
	assert_has(s.to_bbcode(_budget, {}), "[color=%s]FPS 45[/color]" % PerfSnapshot.COLOR_OVER)
	s = _healthy()
	s.max_frame_ms = 40.0
	assert_has(s.to_bbcode(_budget, {}), "[color=%s]max 40.0 ms[/color]" % PerfSnapshot.COLOR_OVER)
	s = _healthy()
	s.physics_hz_measured = 52.0
	assert_has(s.to_bbcode(_budget, {}), "[color=%s]tick 52.0/60 Hz[/color]" % PerfSnapshot.COLOR_OVER)
	s = _healthy()
	s.physics_interpolation = false
	assert_has(s.to_bbcode(_budget, {}), "[color=%s]OFF[/color]" % PerfSnapshot.COLOR_OVER)


func test_extra_lines_are_appended() -> void:
	var extra: Dictionary[String, String] = {"speed": "6.4 m/s"}
	assert_has(_healthy().to_bbcode(_budget, extra), "speed: 6.4 m/s")


func test_net_role_offline_without_peer() -> void:
	var api: SceneMultiplayer = SceneMultiplayer.new()
	assert_eq(PerfSnapshot.describe_net_role(api), "offline")


func test_count_shadow_lights_ignores_hidden_and_shadowless() -> void:
	var root: Node3D = Node3D.new()
	add_child(root)
	var a: DirectionalLight3D = DirectionalLight3D.new()
	a.shadow_enabled = true
	root.add_child(a)
	var b: OmniLight3D = OmniLight3D.new()
	b.shadow_enabled = false
	root.add_child(b)
	var c: SpotLight3D = SpotLight3D.new()
	c.shadow_enabled = true
	c.visible = false
	root.add_child(c)
	assert_eq(PerfSnapshot.count_shadow_lights(root), 1)
	root.queue_free()
