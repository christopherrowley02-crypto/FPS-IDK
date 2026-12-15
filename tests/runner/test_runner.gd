extends Node
## Headless test runner. Discovers `tests/**/test_*.gd` (each extends TestCase),
## runs every `test_*` method, fails a test on any logged engine/script error,
## prints a summary and exits non-zero on failure.
##
## godot --headless --path . res://tests/runner/test_runner.tscn -- [--filter=text] [--dir=res://tests/unit]

const TEST_ROOT: String = "res://tests"
const RUNNER_DIR: String = "res://tests/runner"

var _logger: ErrorCaptureLogger = ErrorCaptureLogger.new()
var _passed: int = 0
var _failed: int = 0
var _failed_ids: PackedStringArray = []


func _ready() -> void:
	OS.add_logger(_logger)
	_reset_user_settings()
	_run.call_deferred()


func _run() -> void:
	var args: Dictionary[String, String] = _parse_user_args()
	var root_dir: String = args.get("dir", TEST_ROOT)
	var filter: String = args.get("filter", "")
	var files: PackedStringArray = _discover(root_dir)
	var started_ms: int = Time.get_ticks_msec()
	print("== Test run: %d file(s) under %s%s" % [files.size(), root_dir,
			"" if filter.is_empty() else " (filter: %s)" % filter])
	# Anything logged before tests start (e.g. a broken autoload) is a failure too.
	_report_stray_errors("startup")
	for path: String in files:
		await _run_file(path, filter)
	var elapsed_s: float = (Time.get_ticks_msec() - started_ms) / 1000.0
	print("")
	if _failed > 0:
		print("Failed tests:")
		for id: String in _failed_ids:
			print("  - %s" % id)
	var total: int = _passed + _failed
	if total == 0:
		print("RESULT: FAIL (no tests ran)")
		_finish(1)
		return
	print("RESULT: %s  %d passed, %d failed, %.2f s" % [
			"PASS" if _failed == 0 else "FAIL", _passed, _failed, elapsed_s])
	_finish(0 if _failed == 0 else 1)


func _finish(code: int) -> void:
	OS.remove_logger(_logger)
	get_tree().quit(code)


func _run_file(path: String, filter: String) -> void:
	var script: GDScript = ResourceLoader.load(path, "GDScript") as GDScript
	var load_errors: PackedStringArray = _logger.take_errors()
	if script == null or not script.can_instantiate() or not load_errors.is_empty():
		_record(path, false, 0, PackedStringArray(["script failed to load"]) + load_errors)
		return
	var instance: Object = script.new()
	if not instance is TestCase:
		_record(path, false, 0, PackedStringArray(["does not extend TestCase"]))
		if instance is Node:
			(instance as Node).free()
		return
	var test: TestCase = instance as TestCase
	var test_names: PackedStringArray = _test_methods(script, path, filter)
	if test_names.is_empty():
		test.free()
		return
	test.name = path.get_file().get_basename()
	add_child(test)
	print("\n-- %s" % path)

	if not await _call_hook(test, &"before_all", path + "::before_all"):
		for test_name: String in test_names:
			_record("%s::%s" % [path, test_name], false, 0,
					PackedStringArray(["skipped: before_all failed"]))
		test.queue_free()
		await get_tree().process_frame
		return

	for test_name: String in test_names:
		await _run_test(test, path, test_name)

	await _call_hook(test, &"after_all", path + "::after_all")
	test.queue_free()
	await get_tree().process_frame
	_report_stray_errors(path + " (teardown)")


func _run_test(test: TestCase, path: String, test_name: String) -> void:
	var id: String = "%s::%s" % [path, test_name]
	_logger.take_errors()
	_logger.take_warnings()
	test._reset_for_test()
	_reset_user_settings()
	var started_us: int = Time.get_ticks_usec()
	var problems: PackedStringArray = []
	var ok: bool = await _call_with_timeout(test, &"before_each", test.timeout_seconds)
	if not ok:
		problems.append("before_each timed out")
	else:
		ok = await _call_with_timeout(test, StringName(test_name), test.timeout_seconds)
		if not ok:
			problems.append("timed out after %.1f s" % test.timeout_seconds)
		if not await _call_with_timeout(test, &"after_each", test.timeout_seconds):
			problems.append("after_each timed out")
	var elapsed_ms: float = (Time.get_ticks_usec() - started_us) / 1000.0

	problems.append_array(test._get_failures())
	var errors: PackedStringArray = _logger.take_errors()
	var expected: int = test._get_expected_error_count()
	if errors.size() != expected:
		if expected > 0:
			problems.append("expected %d logged error(s), got %d" % [expected, errors.size()])
		for e: String in errors:
			problems.append("logged error: %s" % e)
	if problems.is_empty() and test._get_assertion_count() == 0 and expected == 0:
		problems.append("test made no assertions")
	for w: String in _logger.take_warnings():
		print("    warning: %s" % w)
	_record(id, problems.is_empty(), elapsed_ms, problems)


## Every test starts from the shipped settings, and nothing is written to the
## machine's real settings file.
func _reset_user_settings() -> void:
	var settings: UserSettings = get_node_or_null(^"/root/Settings") as UserSettings
	if settings != null:
		settings.storage_path = ""
		settings.reset_to_defaults()


func _call_hook(test: TestCase, hook: StringName, id: String) -> bool:
	_logger.take_errors()
	var ok: bool = await _call_with_timeout(test, hook, test.timeout_seconds)
	var errors: PackedStringArray = _logger.take_errors()
	if ok and errors.is_empty():
		return true
	var problems: PackedStringArray = []
	if not ok:
		problems.append("timed out")
	for e: String in errors:
		problems.append("logged error: %s" % e)
	_record(id, false, 0, problems)
	return false


## Runs `method` (which may be a coroutine). Returns false if it did not finish in time.
func _call_with_timeout(target: Object, method: StringName, timeout_s: float) -> bool:
	var state: Dictionary[String, bool] = {"done": false}
	var invoke: Callable = func() -> void:
		await target.call(method)
		state["done"] = true
	invoke.call()
	var deadline_ms: int = Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while not state["done"]:
		if Time.get_ticks_msec() > deadline_ms:
			return false
		await get_tree().process_frame
	return true


func _record(id: String, passed: bool, elapsed_ms: float, problems: PackedStringArray) -> void:
	if passed:
		_passed += 1
		print("  PASS  %s (%.1f ms)" % [id.get_slice("::", 1) if id.contains("::") else id, elapsed_ms])
		return
	_failed += 1
	_failed_ids.append(id)
	print("  FAIL  %s" % id)
	for p: String in problems:
		print("        %s" % p)


func _report_stray_errors(context: String) -> void:
	var errors: PackedStringArray = _logger.take_errors()
	if not errors.is_empty():
		_record(context, false, 0, errors)


func _test_methods(script: GDScript, path: String, filter: String) -> PackedStringArray:
	var names: PackedStringArray = []
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_") or names.has(method_name):
			continue
		if not filter.is_empty() and not ("%s::%s" % [path, method_name]).contains(filter):
			continue
		names.append(method_name)
	return names


func _discover(dir_path: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		push_error("Test directory not found: %s" % dir_path)
		return found
	for sub: String in dir.get_directories():
		var sub_path: String = dir_path.path_join(sub)
		if sub.begins_with(".") or sub_path == RUNNER_DIR:
			continue
		found.append_array(_discover(sub_path))
	for file: String in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			found.append(dir_path.path_join(file))
	found.sort()
	return found


func _parse_user_args() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			out[arg.substr(2, arg.find("=") - 2)] = arg.substr(arg.find("=") + 1)
	return out
