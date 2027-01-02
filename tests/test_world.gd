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


func test_markers_line_both_runway_edges() -> void:
	var data := WorldData.load_world()
	var spots := World.marker_spots(data)
	var length: float = data.runway.length_ft / World.FEET
	var half_width: float = data.runway.width_ft / World.FEET / 2.0
	for side: float in [-1.0, 1.0]:
		var easts: Array[float] = []
		for spot in spots:
			if signf(spot.y) == side:
				easts.append(spot.x)
				check(absf(spot.y) > half_width and absf(spot.y) < half_width + 3.0,
						"just off the pavement: %s" % spot)
		easts.sort()
		check(easts.size() > 2, "a row on side %s" % side)
		if easts.size() > 2:
			near(easts[0], 0.0, 0.1, "from one end")
			near(easts[-1], length, 0.1, "to the other")
			for i in range(1, easts.size()):
				check(easts[i] - easts[i - 1] <= 60.0, "no more than 60 m apart")
	done()


## They're there to judge height by, so they have to be in view when landing.
func test_markers_are_in_view_on_the_runway() -> void:
	var holder := SubViewport.new()
	holder.size = Vector2i(1280, 326)
	_tree().root.add_child(holder)
	var world: World = (load("res://src/ui/world/world.tscn") as PackedScene).instantiate()
	holder.add_child(world)
	await _tree().process_frame
	var drawn := world.find_child("RunwayMarkers", true, false) as MultiMeshInstance3D
	var spots := World.marker_spots(WorldData.load_world())
	check(drawn != null and drawn.multimesh.instance_count == spots.size(), "one drawn for each spot")
	var sim := Simulation.new()
	sim.place(400.0, 0.0, 3.0, 90.0, 60.0, 3.0)
	world.follow(sim.state)
	var seen := {-1.0: 0, 1.0: 0}
	for spot in spots:
		if world.camera.is_position_in_frustum(Vector3(spot.x, 0.3, -spot.y)):
			seen[signf(spot.y)] += 1
	check(seen[-1.0] > 3 and seen[1.0] > 3, "on both sides: %s" % seen)
	holder.queue_free()
	await _tree().process_frame
	done()


## Haze fades far things into the horizon, which helps in judging distance.
func test_far_things_haze_into_the_horizon() -> void:
	var world: World = (load("res://src/ui/world/world.tscn") as PackedScene).instantiate()
	_tree().root.add_child(world)
	await _tree().process_frame
	var holder := world.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment
	var environment := holder.environment
	check(environment.fog_enabled and environment.fog_mode == Environment.FOG_MODE_DEPTH, "haze by distance")
	var sky := environment.sky.sky_material as ProceduralSkyMaterial
	check(environment.fog_light_color.is_equal_approx(sky.sky_horizon_color), "it meets the sky")
	check(environment.fog_sky_affect == 0.0, "and leaves the sky alone")
	check(sky.ground_bottom_color.is_equal_approx(sky.sky_horizon_color),
			"nothing darker shows past the far edge of the ground")
	check(environment.fog_depth_begin >= 300.0, "the ground being landed on stays clear")
	check(environment.fog_density < 1.0, "landmarks never vanish altogether")
	world.queue_free()
	await _tree().process_frame
	done()
