class_name BuildInfo
extends RefCounted
## Version and build strings shown in the debug overlay and logs.


static func game_name() -> String:
	return str(ProjectSettings.get_setting("application/config/name", "?"))


static func game_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


static func engine_version() -> String:
	return str(Engine.get_version_info().get("string", "?"))


static func build_type() -> String:
	return "debug" if OS.is_debug_build() else "release"


static func summary() -> String:
	return "%s %s (%s) | Godot %s" % [game_name(), game_version(), build_type(), engine_version()]
