extends TestCase
## Radial deadzones and response curves.

const LINEAR: InputSettings.ResponseCurve = InputSettings.ResponseCurve.LINEAR
const STANDARD: InputSettings.ResponseCurve = InputSettings.ResponseCurve.STANDARD
const DYNAMIC: InputSettings.ResponseCurve = InputSettings.ResponseCurve.DYNAMIC


func test_inner_deadzone_is_radial_and_rescales() -> void:
	assert_eq(StickMath.apply_deadzone(Vector2(0.1, 0.0), 0.12, 0.95), Vector2.ZERO, "inside the inner zone")
	assert_eq(StickMath.apply_deadzone(Vector2(0.08, 0.08), 0.12, 0.95), Vector2.ZERO, "diagonal inside (0.113)")
	var just_out: Vector2 = StickMath.apply_deadzone(Vector2(0.0, 0.13), 0.12, 0.95)
	assert_near(just_out.length(), 0.01 / 0.83, 1e-5, "starts from zero, no jump")
	var half: Vector2 = StickMath.apply_deadzone(Vector2(0.0, -0.5), 0.12, 0.95)
	assert_near(half.y, -(0.5 - 0.12) / 0.83, 1e-5)
	assert_near(half.x, 0.0, 1e-6, "direction kept")


func test_outer_deadzone_reaches_full_output() -> void:
	assert_near(StickMath.apply_deadzone(Vector2(0.95, 0.0), 0.12, 0.95).length(), 1.0, 1e-6)
	assert_near(StickMath.apply_deadzone(Vector2(0.7, 0.7), 0.12, 0.95).length(), 1.0, 1e-6, "diagonal corner clamps")


func test_curves_keep_endpoints_and_order() -> void:
	for curve: InputSettings.ResponseCurve in [LINEAR, STANDARD, DYNAMIC]:
		assert_near(StickMath.curve_magnitude(0.0, curve), 0.0, 1e-6)
		assert_near(StickMath.curve_magnitude(1.0, curve), 1.0, 1e-6)
		var prev: float = 0.0
		for i: int in range(1, 21):
			var m: float = StickMath.curve_magnitude(i / 20.0, curve)
			assert_true(m >= prev, "monotonic")
			prev = m
	assert_near(StickMath.curve_magnitude(0.5, LINEAR), 0.5, 1e-6)
	assert_near(StickMath.curve_magnitude(0.5, STANDARD), 0.25, 1e-6)
	assert_true(StickMath.curve_magnitude(0.2, DYNAMIC) < 0.2, "dynamic is fine near the centre")
	assert_true(StickMath.curve_magnitude(0.8, DYNAMIC) > 0.8, "and quick towards the edge")
	var shaped: Vector2 = StickMath.apply_curve(Vector2(0.3, 0.4), STANDARD)
	assert_near(shaped.angle(), Vector2(0.3, 0.4).angle(), 1e-6, "curve keeps direction")
