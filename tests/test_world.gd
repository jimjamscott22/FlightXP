extends TestCase
## The outside view points where the airplane points.


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _forward(world: World) -> Vector3:
	return -world.camera.global_transform.basis.z


func test_camera_follows_the_airplane() -> void:
	var world: World = (load("res://src/ui/world/world.tscn") as PackedScene).instantiate()
	_tree().root.add_child(world)
	await _tree().process_frame
	var sim := Simulation.new()
	sim.place(100.0, 200.0, 300.0, 90.0, 90.0, 0.0)
	world.follow(sim.state)
	check(_forward(world).x > 0.98, "east is +X: %s" % _forward(world))
	near(world.camera.global_position.x, 100.0, 1.0, "east")
	near(world.camera.global_position.z, -200.0, 1.0, "north is -Z")
	near(world.camera.global_position.y, 300.8, 0.2, "the eye sits above the center")
	world.look_direction = "left"
	world.follow(sim.state)
	check(_forward(world).z < -0.98, "left of east is north: %s" % _forward(world))
	world.look_direction = "right"
	world.follow(sim.state)
	check(_forward(world).z > 0.98, "right of east is south")
	world.look_direction = "behind"
	world.follow(sim.state)
	check(_forward(world).x < -0.98, "behind is west")
	world.look_direction = "forward"
	sim.place(0.0, 0.0, 300.0, 0.0, 90.0, 0.0)
	sim.state.basis = FlightModel.attitude(0.0, 0.0, 30.0)
	world.follow(sim.state)
	check(world.camera.global_transform.basis.x.y < -0.4, "banking right drops the right wing")
	world.queue_free()
	await _tree().process_frame
	done()
