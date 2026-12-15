extends TestCase
## Smoke test that the physics server steps at 60 Hz and resolves contacts.

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	add_child(_world)


func after_each() -> void:
	_world.queue_free()


func test_rigid_body_falls_and_rests_on_floor() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(20, 1, 20)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)

	var ball: RigidBody3D = RigidBody3D.new()
	var ball_shape: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.25
	ball_shape.shape = sphere
	ball.add_child(ball_shape)
	ball.position = Vector3(0, 3, 0)
	_world.add_child(ball)

	# Free fall from 2.75 m takes ~0.75 s; give it 2 s of ticks to settle.
	await wait_physics_ticks(120)
	assert_near(ball.position.y, 0.25, 0.05, "ball rests on the floor surface")
	assert_near(ball.position.x, 0.0, 0.01)
	assert_true(ball.linear_velocity.length() < 0.1, "ball has settled")


func test_tick_delta_is_one_sixtieth() -> void:
	assert_near(get_physics_process_delta_time(), 1.0 / 60.0, 1e-9)
