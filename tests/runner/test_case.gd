class_name TestCase
extends Node
## Base class for every test file. Public methods named `test_*` run in
## declaration order. Hooks and tests may `await` (frames, physics ticks).
##
## Any engine or script error logged while a test runs fails that test, unless
## the test declared it up front with `expect_errors(n)`.

## Seconds a single test may take before the runner fails it.
var timeout_seconds: float = 30.0

var _failures: PackedStringArray = []
var _assertions: int = 0
var _expected_errors: int = 0


func before_all() -> void:
	pass


func after_all() -> void:
	pass


func before_each() -> void:
	pass


func after_each() -> void:
	pass


# --- Runner interface -------------------------------------------------------

func _reset_for_test() -> void:
	_failures.clear()
	_assertions = 0
	_expected_errors = 0


func _get_failures() -> PackedStringArray:
	return _failures


func _get_assertion_count() -> int:
	return _assertions


func _get_expected_error_count() -> int:
	return _expected_errors


# --- Assertions ---------------------------------------------------------------

func fail(message: String) -> void:
	_failures.append("%s  [%s]" % [message, _caller_location()])


func expect_errors(count: int) -> void:
	_expected_errors += count


func assert_true(condition: bool, message: String = "") -> void:
	_assertions += 1
	if not condition:
		fail(_join("expected true", message))


func assert_false(condition: bool, message: String = "") -> void:
	_assertions += 1
	if condition:
		fail(_join("expected false", message))


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	_assertions += 1
	if not _variants_equal(actual, expected):
		fail(_join("expected %s, got %s" % [var_to_str(expected), var_to_str(actual)], message))


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	_assertions += 1
	if _variants_equal(actual, unexpected):
		fail(_join("expected a value other than %s" % var_to_str(unexpected), message))


func assert_near(actual: float, expected: float, tolerance: float, message: String = "") -> void:
	_assertions += 1
	if absf(actual - expected) > tolerance:
		fail(_join("expected %s ± %s, got %s" % [expected, tolerance, actual], message))


func assert_between(actual: float, low: float, high: float, message: String = "") -> void:
	_assertions += 1
	if actual < low or actual > high:
		fail(_join("expected %s in [%s, %s]" % [actual, low, high], message))


func assert_not_null(value: Variant, message: String = "") -> void:
	_assertions += 1
	if value == null:
		fail(_join("expected non-null", message))


func assert_has(container: Variant, item: Variant, message: String = "") -> void:
	_assertions += 1
	var found: bool = false
	if container is Array:
		found = (container as Array).has(item)
	elif container is Dictionary:
		found = (container as Dictionary).has(item)
	elif container is PackedStringArray:
		found = (container as PackedStringArray).has(item as String)
	elif container is String:
		found = (container as String).contains(item as String)
	else:
		fail(_join("assert_has: unsupported container %s" % type_string(typeof(container)), message))
		return
	if not found:
		fail(_join("expected %s to contain %s" % [_short(container), var_to_str(item)], message))


# --- Waiting helpers ---------------------------------------------------------

func wait_frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func wait_physics_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


# --- Internals -----------------------------------------------------------------

func _variants_equal(a: Variant, b: Variant) -> bool:
	# Godot's == errors on mismatched types (e.g. int vs String); compare types first.
	var ta: int = typeof(a)
	var tb: int = typeof(b)
	var numeric: Array[int] = [TYPE_INT, TYPE_FLOAT]
	if ta != tb and not (numeric.has(ta) and numeric.has(tb)):
		return false
	return a == b


func _join(base: String, message: String) -> String:
	return base if message.is_empty() else "%s: %s" % [message, base]


func _short(value: Variant) -> String:
	var s: String = var_to_str(value)
	return s if s.length() <= 120 else s.substr(0, 117) + "..."


func _caller_location() -> String:
	# get_stack() is available in debug builds (the editor binary used for tests).
	for frame: Dictionary in get_stack():
		var source: String = frame.get("source", "")
		if source != "res://tests/runner/test_case.gd":
			return "%s:%d" % [source, frame.get("line", 0)]
	return "?"
