extends Node
## Loads a scene, lets it run for a number of frames, saves a PNG of the window
## and quits. Used for visual checks from a windowed (e.g. Xvfb) run:
##   godot --path . res://tools/screenshot/screenshot.tscn -- \
##       --scene=res://src/levels/render_check/render_check.tscn --out=/abs/shot.png --frames=90

var _frames_left: int = 90
var _out_path: String = ""


func _ready() -> void:
	var args: Dictionary[String, String] = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			args[arg.substr(2, arg.find("=") - 2)] = arg.substr(arg.find("=") + 1)
	var scene_path: String = args.get("scene", str(ProjectSettings.get_setting("application/run/main_scene")))
	_out_path = args.get("out", "user://screenshot.png")
	_frames_left = int(args.get("frames", "90"))
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_error("screenshot: cannot load scene %s" % scene_path)
		get_tree().quit(1)
		return
	add_child(packed.instantiate())


func _process(_delta: float) -> void:
	_frames_left -= 1
	if _frames_left > 0:
		return
	set_process(false)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: Error = image.save_png(_out_path)
	print("screenshot: %s (%dx%d) err=%d" % [ProjectSettings.globalize_path(_out_path), image.get_width(), image.get_height(), err])
	get_tree().quit(0 if err == OK else 1)
