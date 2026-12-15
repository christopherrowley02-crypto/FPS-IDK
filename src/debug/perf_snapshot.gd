class_name PerfSnapshot
extends RefCounted
## One sample of runtime performance figures plus the formatting rules that
## turn it into debug-overlay text. Capturing reads engine monitors; formatting
## is pure so it can be tested with hand-made snapshots.

const COLOR_NORMAL: String = "#dfe8ef"
const COLOR_DIM: String = "#8fa3b3"
const COLOR_OVER: String = "#ff5a4f"
## A frame longer than this multiple of the frame budget is flagged as a hitch.
const HITCH_FACTOR: float = 2.0
## Average FPS this far below target (in frames) is flagged.
const FPS_TOLERANCE: float = 1.0

var avg_fps: float = 0.0
var avg_frame_ms: float = 0.0
var max_frame_ms: float = 0.0
var low_1pct_fps: float = 0.0
var process_ms: float = 0.0
var physics_ms: float = 0.0
var physics_hz_target: int = 0
var physics_hz_measured: float = 0.0
var physics_interpolation: bool = false
var draw_calls: int = 0
var primitives: int = 0
var objects: int = 0
var shadow_lights: int = 0
var static_memory_bytes: int = 0
var video_memory_bytes: int = 0
var renderer: String = ""
var driver: String = ""
var adapter: String = ""
var net_role: String = ""
var build: String = ""


## Reads the engine's performance monitors. `frame_stats`, `measured_hz` and
## `shadow_lights` come from the overlay, which samples them over time.
static func capture(tree: SceneTree, frame_stats: FrameStats, measured_hz: float,
		shadow_light_count: int) -> PerfSnapshot:
	var s: PerfSnapshot = PerfSnapshot.new()
	s.avg_fps = frame_stats.average_fps()
	s.avg_frame_ms = frame_stats.average_ms()
	s.max_frame_ms = frame_stats.max_ms()
	s.low_1pct_fps = frame_stats.one_percent_low_fps()
	s.process_ms = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	s.physics_ms = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	s.physics_hz_target = Engine.physics_ticks_per_second
	s.physics_hz_measured = measured_hz
	s.physics_interpolation = tree.physics_interpolation
	s.draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	s.primitives = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	s.objects = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	s.shadow_lights = shadow_light_count
	s.static_memory_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	s.video_memory_bytes = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	s.renderer = RenderingServer.get_current_rendering_method()
	s.driver = RenderingServer.get_current_rendering_driver_name()
	s.adapter = RenderingServer.get_video_adapter_name()
	s.net_role = describe_net_role(tree.get_multiplayer())
	s.build = BuildInfo.summary()
	return s


static func describe_net_role(api: MultiplayerAPI) -> String:
	if api == null or api.multiplayer_peer == null or api.multiplayer_peer is OfflineMultiplayerPeer:
		return "offline"
	if api.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return "connecting"
	if api.is_server():
		return "server (%d peer%s)" % [api.get_peers().size(), "" if api.get_peers().size() == 1 else "s"]
	return "client #%d" % api.get_unique_id()


## Counts visible Light3D nodes that cast real-time shadows under `root`.
static func count_shadow_lights(root: Node) -> int:
	var total: int = 0
	for node: Node in root.find_children("*", "Light3D", true, false):
		var light: Light3D = node as Light3D
		if light.shadow_enabled and light.is_visible_in_tree():
			total += 1
	return total


func to_bbcode(budget: PerfBudget, extra_lines: Dictionary[String, String]) -> String:
	var lines: PackedStringArray = []
	var fps_low: bool = budget.target_fps > 0 and avg_fps < budget.target_fps - FPS_TOLERANCE
	var hitch: bool = budget.frame_time_budget_ms() > 0.0 \
			and max_frame_ms > budget.frame_time_budget_ms() * HITCH_FACTOR
	lines.append("%s %s | %s | %s" % [
		_c("FPS %d" % roundi(avg_fps), fps_low),
		_c("%.1f ms" % avg_frame_ms, fps_low),
		_c("max %.1f ms" % max_frame_ms, hitch),
		_c("1%% low %d" % roundi(low_1pct_fps), budget.target_fps > 0 and low_1pct_fps < budget.target_fps * 0.9),
	])
	var tick_off: bool = physics_hz_measured > 0.0 and absf(physics_hz_measured - physics_hz_target) > 1.5
	lines.append("CPU %.2f ms | phys %.2f ms | %s | interp %s" % [
		process_ms, physics_ms,
		_c("tick %.1f/%d Hz" % [physics_hz_measured, physics_hz_target], tick_off),
		"on" if physics_interpolation else _c("OFF", true),
	])
	lines.append("%s | %s | objects %d" % [
		_c("draw %d/%d" % [draw_calls, budget.max_draw_calls], budget.draw_calls_over(draw_calls)),
		_c("tris %s/%s" % [_compact(primitives), _compact(budget.max_visible_primitives)],
				budget.primitives_over(primitives)),
		objects,
	])
	lines.append(_c("shadow lights %d/%d" % [shadow_lights, budget.max_shadow_casting_lights],
			budget.shadow_lights_over(shadow_lights)))
	lines.append("RAM %s | VRAM %s" % [_mib(static_memory_bytes), _mib(video_memory_bytes)])
	lines.append("[color=%s]%s · %s · %s[/color]" % [COLOR_DIM, renderer, driver, adapter])
	lines.append("net %s" % net_role)
	for key: String in extra_lines:
		lines.append("%s: %s" % [key, extra_lines[key]])
	lines.append("[color=%s]%s[/color]" % [COLOR_DIM, build])
	return "[color=%s]%s[/color]" % [COLOR_NORMAL, "\n".join(lines)]


static func _c(text: String, over: bool) -> String:
	return "[color=%s]%s[/color]" % [COLOR_OVER, text] if over else text


static func _compact(n: int) -> String:
	if n >= 1000000:
		return "%.2fM" % (n / 1000000.0)
	if n >= 1000:
		return "%.1fk" % (n / 1000.0)
	return str(n)


static func _mib(bytes: int) -> String:
	return "%.1f MB" % (bytes / 1048576.0)
