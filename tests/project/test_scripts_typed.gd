extends TestCase
## Every project script must compile with untyped declarations treated as errors.

const SCRIPT_ROOTS: PackedStringArray = ["res://src", "res://tests", "res://tools"]


func _collect(dir_path: String, out: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		if not sub.begins_with("."):
			_collect(dir_path.path_join(sub), out)
	for file: String in dir.get_files():
		if file.ends_with(".gd"):
			out.append(dir_path.path_join(file))


func test_all_project_scripts_compile_strictly() -> void:
	var scripts: PackedStringArray = []
	for root: String in SCRIPT_ROOTS:
		_collect(root, scripts)
	assert_true(scripts.size() >= 10, "found the project's scripts (%d)" % scripts.size())
	# Every compile uses the project's warning-as-error settings, so a script with
	# an untyped declaration fails to load: it logs parse errors (which fail this
	# test through the runner's logger) and cannot be instantiated.
	for path: String in scripts:
		var script: GDScript = ResourceLoader.load(path, "GDScript") as GDScript
		assert_not_null(script, "loads: %s" % path)
		if script != null:
			assert_true(script.can_instantiate() or script.is_abstract(), "compiles strictly: %s" % path)


func test_untyped_code_is_rejected() -> void:
	# Proves the setting is live: an untyped declaration must fail to compile.
	var probe_path: String = "user://typing_probe_untyped.gd"
	var file: FileAccess = FileAccess.open(probe_path, FileAccess.WRITE)
	file.store_string("extends RefCounted\nvar untyped = 5\n")
	file.close()
	# One parse error from the declaration, one "failed to load script" error.
	expect_errors(2)
	var script: GDScript = ResourceLoader.load(probe_path, "GDScript", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	assert_true(script == null or not script.can_instantiate(), "untyped declaration must be a compile error")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(probe_path))
