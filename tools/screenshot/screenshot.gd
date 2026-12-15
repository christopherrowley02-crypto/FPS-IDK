extends Node
## Loads a scene, lets it run for a number of frames, saves a PNG of the window
## and quits. Used for visual checks from a windowed (e.g. Xvfb) run:
##   godot --path . res://tools/screenshot/screenshot.tscn -- \
##       --scene=res://src/levels/render_check/render_check.tscn --out=/abs/shot.png --frames=90
## Optional: --pose=hip|ads|fire|hipfire|sprint|reload --weapon=<index> --yaw=<deg>
## --pitch=<deg> poses the scene's LocalPlayer with scripted input (PoseDriver).
## --press=<id>[,<id>] presses the level's options-menu entries (e.g. return_fire).
## --tab=<index> then shows that settings tab (with --press=settings; 2 = Look).
## --after_hurt=<frames> captures that many frames after the player first takes
## damage (or after --frames if that comes first).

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
	if args.has("pose"):
		var driver: PoseDriver = PoseDriver.new()
		driver.pose = args["pose"]
		driver.weapon = int(args.get("weapon", "0"))
		driver.yaw_deg = float(args.get("yaw", "0"))
		driver.pitch_deg = float(args.get("pitch", "0"))
		add_child(driver)
	if args.has("after_hurt"):
		var player: LocalPlayer = PoseDriver._find_player(self)
		var after: int = int(args["after_hurt"])
		player.health.damaged.connect(func(_info: DamageInfo) -> void: _frames_left = mini(_frames_left, after),
				CONNECT_ONE_SHOT)
	if args.has("press"):
		var menu: GameMenu = _find_menu(self)
		if menu == null:
			push_error("screenshot: --press needs a level with a GameMenu")
		else:
			for id: String in args["press"].split(","):
				menu.button(StringName(id)).pressed.emit()
			if args.has("tab"):
				menu.settings_menu.show_tab(int(args["tab"]))


static func _find_menu(node: Node) -> GameMenu:
	if node is GameMenu:
		return node as GameMenu
	for child: Node in node.get_children():
		var found: GameMenu = _find_menu(child)
		if found != null:
			return found
	return null


func _process(_delta: float) -> void:
	_frames_left -= 1
	if _frames_left > 0:
		return
	set_process(false)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: Error = image.save_png(_out_path)
	print("screenshot: %s (%dx%d) err=%d" % [ProjectSettings.globalize_path(_out_path), image.get_width(), image.get_height(), err])
	# Free the scene first and give the audio thread time to release the sounds that
	# were still playing; quitting mid-sound leaves their streams referenced at exit.
	for child: Node in get_children():
		child.queue_free()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if err == OK else 1)
