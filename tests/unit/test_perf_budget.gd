extends TestCase
## The budget resource must carry SPEC §2's starting budgets.

const BUDGET_PATH: String = "res://data/debug/perf_budget.tres"


func test_budget_matches_spec() -> void:
	var b: PerfBudget = load(BUDGET_PATH) as PerfBudget
	assert_not_null(b)
	assert_eq(b.target_fps, 60, "steady 60 fps target")
	assert_eq(b.max_draw_calls, 200, "at most 200 draw calls")
	assert_eq(b.max_visible_primitives, 300000, "300k visible triangles")
	assert_eq(b.max_shadow_casting_lights, 1, "one real-time shadow-casting light")


func test_budget_checks() -> void:
	var b: PerfBudget = load(BUDGET_PATH) as PerfBudget
	assert_near(b.frame_time_budget_ms(), 16.6667, 0.001)
	assert_false(b.draw_calls_over(200))
	assert_true(b.draw_calls_over(201))
	assert_false(b.primitives_over(300000))
	assert_true(b.primitives_over(300001))
	assert_false(b.shadow_lights_over(1))
	assert_true(b.shadow_lights_over(2))


func test_script_defaults_are_zero_so_data_lives_in_tres() -> void:
	var fresh: PerfBudget = PerfBudget.new()
	assert_eq(fresh.max_draw_calls, 0)
	assert_eq(fresh.max_visible_primitives, 0)
	assert_eq(fresh.target_fps, 0)
