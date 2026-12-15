extends TestCase
## Guards the Android export preset (the APK itself is built by tools/export_android.sh).

var _cfg: ConfigFile = ConfigFile.new()
var _section: String = ""


func before_all() -> void:
	assert_eq(_cfg.load("res://export_presets.cfg"), OK)
	for s: String in _cfg.get_sections():
		if not s.ends_with(".options") and _cfg.get_value(s, "platform", "") == "Android":
			_section = s


func _opt(key: String) -> Variant:
	return _cfg.get_value(_section + ".options", key, null)


func test_android_preset_exists() -> void:
	assert_ne(_section, "", "an Android preset is defined")
	assert_eq(_cfg.get_value(_section, "name", ""), "Android", "scripts export the preset by this name")


func test_arm64_only() -> void:
	assert_eq(_opt("architectures/arm64-v8a"), true)
	assert_eq(_opt("architectures/armeabi-v7a"), false)
	assert_eq(_opt("architectures/x86"), false)
	assert_eq(_opt("architectures/x86_64"), false)


func test_package_identity_is_valid() -> void:
	var unique: String = _opt("package/unique_name")
	var re: RegEx = RegEx.create_from_string("^[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)+$")
	assert_not_null(re.search(unique), "reverse-DNS package name: %s" % unique)
	assert_eq(_opt("package/signed"), true)
	assert_eq(_opt("version/name"), ProjectSettings.get_setting("application/config/version"),
			"APK version matches the project version")


func test_dev_folders_are_not_shipped() -> void:
	var excludes: String = _cfg.get_value(_section, "exclude_filter", "")
	for folder: String in ["tests/*", "tools/*", "docs/*", "build/*"]:
		assert_has(excludes, folder)


func test_fullscreen_landscape_game() -> void:
	assert_eq(_opt("screen/immersive_mode"), true)
	assert_eq(_opt("gradle_build/use_gradle_build"), false, "prebuilt template; no NDK needed")
