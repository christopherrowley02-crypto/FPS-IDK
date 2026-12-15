extends TestCase
## Self-test of the assertion helpers, so a broken framework cannot pass silently.

var _probe: TestCase


func before_each() -> void:
	_probe = TestCase.new()


func after_each() -> void:
	_probe.free()


func test_passing_assertions_record_nothing() -> void:
	_probe.assert_true(true)
	_probe.assert_eq(3, 3)
	_probe.assert_eq(2, 2.0, "int and float compare by value")
	_probe.assert_near(1.0, 1.05, 0.1)
	_probe.assert_has([1, 2], 2)
	_probe.assert_has("abc", "b")
	assert_eq(_probe._get_failures().size(), 0)
	assert_eq(_probe._get_assertion_count(), 6)


func test_failing_assertions_are_recorded() -> void:
	_probe.assert_true(false)
	_probe.assert_eq(1, 2)
	_probe.assert_eq(1, "1", "mismatched types never compare equal")
	_probe.assert_near(1.0, 2.0, 0.5)
	_probe.assert_between(5.0, 0.0, 1.0)
	_probe.assert_has([1], 3)
	assert_eq(_probe._get_failures().size(), 6)


func test_failure_message_points_at_caller() -> void:
	_probe.assert_eq(1, 2, "context")
	var msg: String = _probe._get_failures()[0]
	assert_has(msg, "context")
	assert_has(msg, "test_test_case.gd:")


func test_expected_errors_are_counted() -> void:
	expect_errors(1)
	push_error("deliberate error to prove the runner captures logged errors")
	assert_eq(_get_expected_error_count(), 1)
