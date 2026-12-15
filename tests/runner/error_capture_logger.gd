class_name ErrorCaptureLogger
extends Logger
## Collects every engine/script/shader error and warning so the test runner can
## fail the test that produced it. Called from any thread, so access is locked.

var _mutex: Mutex = Mutex.new()
var _errors: PackedStringArray = []
var _warnings: PackedStringArray = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	var text: String = rationale if not rationale.is_empty() else code
	var where: String = "%s:%d (%s)" % [file, line, function]
	# Prefer the innermost GDScript frame: push_error() reports a C++ location otherwise.
	for bt: ScriptBacktrace in script_backtraces:
		if bt.get_frame_count() > 0:
			where = "%s:%d (%s)" % [bt.get_frame_file(0), bt.get_frame_line(0), bt.get_frame_function(0)]
			break
	var entry: String = "%s @ %s" % [text, where]
	_mutex.lock()
	if error_type == Logger.ERROR_TYPE_WARNING:
		_warnings.append(entry)
	else:
		_errors.append(entry)
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


## Returns and clears the errors logged since the last call.
func take_errors() -> PackedStringArray:
	_mutex.lock()
	var out: PackedStringArray = _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return out


## Returns and clears the warnings logged since the last call.
func take_warnings() -> PackedStringArray:
	_mutex.lock()
	var out: PackedStringArray = _warnings.duplicate()
	_warnings.clear()
	_mutex.unlock()
	return out
