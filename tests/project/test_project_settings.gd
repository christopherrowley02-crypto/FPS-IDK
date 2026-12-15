extends TestCase
## Guards SPEC §2's technical ground rules against accidental edits to project.godot.


func _setting(key: String) -> Variant:
	assert_true(ProjectSettings.has_setting(key), "setting exists: %s" % key)
	return ProjectSettings.get_setting(key)


func test_physics_is_jolt_at_fixed_60hz_with_interpolation() -> void:
	assert_eq(_setting("physics/3d/physics_engine"), "Jolt Physics")
	assert_eq(_setting("physics/common/physics_ticks_per_second"), 60)
	assert_eq(Engine.physics_ticks_per_second, 60)
	assert_eq(_setting("physics/common/physics_interpolation"), true)
	assert_true(get_tree().physics_interpolation, "interpolation active at runtime")
	assert_eq(_setting("physics/common/physics_jitter_fix"), 0.0, "no clock smoothing in a netgame")


func test_renderer_is_mobile_with_compatibility_fallback() -> void:
	assert_eq(_setting("rendering/renderer/rendering_method"), "mobile")
	assert_eq(_setting("rendering/renderer/rendering_method.mobile"), "mobile")
	assert_eq(_setting("rendering/rendering_device/fallback_to_opengl3"), true)
	assert_eq(_setting("rendering/textures/vram_compression/import_etc2_astc"), true,
			"Android export needs ETC2/ASTC textures")


func test_untyped_declarations_are_errors() -> void:
	assert_eq(_setting("debug/gdscript/warnings/untyped_declaration"), 2, "2 = Error")


func test_landscape_mobile_display() -> void:
	assert_eq(_setting("display/window/handheld/orientation"), DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	assert_eq(_setting("display/window/stretch/mode"), "canvas_items")
	assert_eq(_setting("display/window/stretch/aspect"), "expand", "fills 19.5:9 phones")


func test_main_scene_and_autoloads_resolve() -> void:
	var main: String = _setting("application/run/main_scene")
	assert_true(ResourceLoader.exists(main), "main scene exists: %s" % main)
	assert_not_null(get_tree().root.get_node_or_null(^"DebugOverlay"), "DebugOverlay autoload is live")


func test_debug_overlay_toggle_is_bound() -> void:
	assert_true(InputMap.has_action(&"debug_overlay_toggle"))
	var has_f3: bool = false
	for ev: InputEvent in InputMap.action_get_events(&"debug_overlay_toggle"):
		var key: InputEventKey = ev as InputEventKey
		if key != null and key.physical_keycode == KEY_F3:
			has_f3 = true
	assert_true(has_f3, "F3 toggles the overlay")
