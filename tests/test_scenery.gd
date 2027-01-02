extends TestCase
## What stands on the ground can be flown into.


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## An airplane level in the air at (east, north, height) in meters.
func _at(east: float, north: float, height: float, heading := 90.0) -> AirplaneState:
	var sim := Simulation.new()
	sim.place(east, north, height, heading, 60.0, 0.0)
	return sim.state


func _crash(state: AirplaneState) -> String:
	return CrashRules.check(state, WorldData.load_world(), false)


func test_everything_you_see_standing_is_solid() -> void:
	var world: World = (load("res://src/ui/world/world.tscn") as PackedScene).instantiate()
	_tree().root.add_child(world)
	await _tree().process_frame
	var standing := 0
	var missed: Array[Vector3] = []
	for node: Node in world.get_children():
		var part := node as MeshInstance3D
		if part == null or part.mesh is PlaneMesh:  # the ground
			continue
		standing += 1
		var at := part.position  # x east, y up, z south
		if _crash(_at(at.x, -at.z, at.y)) == "":
			missed.append(at)
	check(standing > 100, "looked at the town, tower, hangar and trees: %d" % standing)
	check(missed.is_empty(), "%d of %d can be flown through, such as %s"
			% [missed.size(), standing, missed.slice(0, 3)])
	world.queue_free()
	await _tree().process_frame
	done()


func test_the_reason_names_what_was_hit() -> void:
	var data := WorldData.load_world()
	var tower: Dictionary = data.landmarks.water_tower
	var tank := _crash(_at(tower.east_m, tower.north_m, tower.height_m + 6.0))
	check(tank.contains("water tower"), "the tank: '%s'" % tank)
	var hangar := _crash(_at(data.pad.east_m - 5.0, data.pad.north_m - 60.0, 5.0))
	check(hangar.contains("hangar"), "the hangar: '%s'" % hangar)
	done()


## The airplane is 11 m across, so a wingtip counts even when the middle misses.
func test_a_wingtip_can_clip_the_tower() -> void:
	var tower: Dictionary = WorldData.load_world().landmarks.water_tower
	# Heading east, the leg at (-5, -5) is 4 m off to the right of this path.
	var east: float = tower.east_m - 5.0
	var north: float = tower.north_m - 5.0 + 4.0
	check(_crash(_at(east, north, 20.0)).contains("water tower"), "clipped")
	check(_crash(_at(east, north + 12.0, 60.0)) == "", "but well clear above and beside is fine")
	done()


func test_clear_air_and_the_airport_are_safe() -> void:
	var data := WorldData.load_world()
	var tower: Dictionary = data.landmarks.water_tower
	var town: Dictionary = data.landmarks.town
	check(_crash(_at(tower.east_m, tower.north_m, tower.height_m + 30.0)) == "", "over the tower")
	check(_crash(_at(town.east_m, town.north_m, 60.0)) == "", "over the town")
	check(_crash(_at(data.pad.east_m - 5.0, data.pad.north_m - 60.0, 20.0)) == "", "over the hangar")
	for spot: Dictionary in [data.pad, data.line_up]:
		var sim := Simulation.new()
		sim.reset({})
		sim.state.position = Vector3(spot.north_m, spot.east_m, -FlightModel.PARKED_HEIGHT)
		sim.state.basis = FlightModel.attitude(spot.heading_deg, FlightModel.PARKED_PITCH_DEG)
		sim.state.on_ground = true
		check(_crash(sim.state) == "", "parked at %s" % spot)
	done()


func test_a_pitched_roof_is_solid_only_under_its_slopes() -> void:
	# 20 m east to west, 4 m from eaves to ridge, 30 m north to south.
	var roof := Scenery.Part.new(Scenery.Shape.GABLE, "roof", "a building", Vector2.ZERO, 10.0, Vector3(20, 4, 30))
	check(roof.holds(Vector3(0, 13.5, 0)), "under the ridge")  # (east, height, north)
	check(roof.holds(Vector3(9, 10.2, 0)), "low by the eaves")
	check(not roof.holds(Vector3(9, 13, 0)), "but not above the slope")
	check(roof.holds(Vector3(0, 13.5, 14)), "the ridge runs the whole length")
	roof.along_east = true
	check(roof.holds(Vector3(9, 13.5, 0)), "turned, the ridge runs east")
	check(not roof.holds(Vector3(0, 13, 14)), "and it slopes away to the north")
	done()


func test_every_building_has_a_pitched_roof() -> void:
	var walls: Array[Scenery.Part] = []
	var roofs: Array[Scenery.Part] = []
	for part in Scenery.parts(WorldData.load_world()):
		if part.kind in ["wall", "hangar"]:
			walls.append(part)
		elif part.kind in ["roof", "hangar_roof"]:
			roofs.append(part)
	check(walls.size() > 10 and walls.size() == roofs.size(), "a roof for each: %d, %d" % [walls.size(), roofs.size()])
	for i in mini(walls.size(), roofs.size()):
		check(roofs[i].shape == Scenery.Shape.GABLE and roofs[i].base == walls[i].size.y, "sloped, on the walls")
	done()


func test_trees_have_a_trunk_under_their_branches() -> void:
	var parts := Scenery.parts(WorldData.load_world())
	var trunks := parts.filter(func(part: Scenery.Part) -> bool: return part.kind == "trunk")
	check(trunks.size() > 100, "trunks: %d" % trunks.size())
	var top := 0.0
	for part in parts:
		if part.kind in ["trunk", "tree"]:
			top = maxf(top, part.base + part.size.y)
	near(top, 11.0, 0.001, "still the known height to judge a landing by")
	if not trunks.is_empty():
		var trunk: Scenery.Part = trunks[0]
		check(_crash(_at(trunk.east, trunk.north, 1.0)).contains("trees"), "the trunk is solid")
		var beside := Vector3(trunk.east + 2.5, 1.0, trunk.north)
		check(not parts.any(func(part: Scenery.Part) -> bool: return part.holds(beside)),
				"and there is room under the branches")
	done()


func test_buildings_have_windows_and_the_hangar_a_door() -> void:
	var world: World = (load("res://src/ui/world/world.tscn") as PackedScene).instantiate()
	_tree().root.add_child(world)
	await _tree().process_frame
	var styles := {0: 0, 2: 0}
	for node: Node in world.get_children():
		var drawn := node as MeshInstance3D
		var material := drawn.material_override as ShaderMaterial if drawn != null else null
		if material == null or drawn.mesh is PlaneMesh:
			continue
		var style: int = material.get_shader_parameter("style")
		if styles.has(style):
			styles[style] += 1
	var walls := Scenery.parts(WorldData.load_world()).filter(
			func(part: Scenery.Part) -> bool: return part.kind == "wall").size()
	check(styles[0] == walls, "windows on every building: %d of %d" % [styles[0], walls])
	check(styles[2] == 1, "a door on the hangar")
	world.queue_free()
	await _tree().process_frame
	done()
