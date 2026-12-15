extends TestCase
## The Milestone 0 render check scene (renderer and scale check, kept for lighting
## comparisons) loads cleanly and respects the lighting budget.

const SCENE: String = "res://src/levels/render_check/render_check.tscn"

var _scene: Node


func before_all() -> void:
	_scene = (load(SCENE) as PackedScene).instantiate()
	add_child(_scene)


func after_all() -> void:
	_scene.queue_free()


func test_runs_frames_without_errors() -> void:
	await wait_frames(10)
	await wait_physics_ticks(10)
	assert_true(_scene.is_inside_tree())


func test_one_shadow_casting_light() -> void:
	var budget: PerfBudget = load("res://data/debug/perf_budget.tres") as PerfBudget
	var lights: int = PerfSnapshot.count_shadow_lights(_scene)
	assert_eq(lights, 1)
	assert_false(budget.shadow_lights_over(lights))


func test_camera_uses_horizontal_fov_in_spec_range() -> void:
	var cam: Camera3D = _scene.find_child("Camera", true, false) as Camera3D
	assert_not_null(cam)
	assert_eq(cam.keep_aspect, Camera3D.KEEP_WIDTH, "fov is horizontal")
	assert_between(cam.fov, 70.0, 100.0, "SPEC §9 horizontal FOV range")


func test_container_scale_is_real_world() -> void:
	var a: MeshInstance3D = _scene.find_child("ContainerA", true, false) as MeshInstance3D
	var box: BoxMesh = a.mesh as BoxMesh
	assert_eq(box.size, Vector3(6.06, 2.59, 2.44), "ISO 20 ft container in metres")
