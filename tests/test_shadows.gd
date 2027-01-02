extends TestCase
## Scenery throws shadows on the ground, away from the sun that lights it.

## Sunlight heading east and 45 degrees down: a shadow is as long as its caster is tall.
var _east_sun := Vector3(1.0, -1.0, 0.0).normalized()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _cast_one(shape: Scenery.Shape, spot: Vector2, base: float, size: Vector3) -> Shadows:
	var parts: Array[Scenery.Part] = [Scenery.Part.new(shape, "wall", "a thing", spot, base, size)]
	return Shadows.cast(parts, _east_sun)


func test_a_box_throws_its_shadow_away_from_the_sun() -> void:
	var shadows := _cast_one(Scenery.Shape.BOX, Vector2(100, 200), 0.0, Vector3(10, 20, 10))
	check(shadows.at(100, 200) > 0.9, "under it")
	check(shadows.at(120, 200) > 0.9, "and 20 m east, as far as it is tall")
	check(shadows.at(130, 200) < 0.1, "no further")
	check(shadows.at(90, 200) < 0.1, "nothing on the sunny side")
	check(shadows.at(115, 212) < 0.1, "nor off to one side")
	done()


func test_a_cone_throws_a_pointed_shadow() -> void:
	var shadows := _cast_one(Scenery.Shape.CONE, Vector2.ZERO, 0.0, Vector3(8, 20, 8))
	check(shadows.at(15, 0) > 0.5, "towards the tip")
	check(shadows.at(0, 3) > 0.5, "wide at the trunk")
	check(shadows.at(15, 3) < 0.1, "and narrow at the far end")
	done()


func test_a_raised_ball_throws_its_shadow_well_away() -> void:
	var shadows := _cast_one(Scenery.Shape.BALL, Vector2.ZERO, 40.0, Vector3(18, 14, 18))
	check(shadows.at(0, 0) < 0.1, "nothing underneath")
	check(shadows.at(47, 0) > 0.9, "it lands as far east as the ball is high")
	done()


func test_the_ground_shows_every_building_and_tree_its_shadow() -> void:
	var world: World = (load("res://src/ui/world/world.tscn") as PackedScene).instantiate()
	_tree().root.add_child(world)
	await _tree().process_frame
	var light := world.find_children("*", "DirectionalLight3D", true, false)[0] as DirectionalLight3D
	var sun := -light.global_basis.z
	var material := world._ground.material_override as ShaderMaterial
	var mask := material.get_shader_parameter("shadows") as Texture2D
	check(mask != null, "the ground has a shadow mask")
	if mask != null:
		check(mask.get_width() <= 4096 and mask.get_height() <= 4096, "small enough for any graphics card")
		var image := mask.get_image()
		var area: Vector4 = material.get_shader_parameter("shadow_area")  # west, south, wide, deep
		var dark := func(spot: Vector2) -> float:
			var u := (spot.x - area.x) / area.z
			var v := (spot.y - area.y) / area.w
			if u < 0.0 or u >= 1.0 or v < 0.0 or v >= 1.0:
				return 0.0
			return image.get_pixel(int(u * image.get_width()), int(v * image.get_height())).r
		var missed := 0
		var parts := Scenery.parts(WorldData.load_world())
		for part in parts:
			var height := part.base + part.size.y / 2.0
			var thrown := Vector2(sun.x, -sun.z) * height / -sun.y
			if dark.call(Vector2(part.east, part.north) + thrown) < 0.3:
				missed += 1
		check(missed == 0, "%d of %d throw no shadow" % [missed, parts.size()])
		for east in range(0, 1500, 50):
			check(dark.call(Vector2(east, 0.0)) == 0.0, "the runway is clear at %d m" % east)
	world.queue_free()
	await _tree().process_frame
	done()


func test_a_pitched_roof_throws_its_ridge_shadow() -> void:
	var shadows := _cast_one(Scenery.Shape.GABLE, Vector2.ZERO, 0.0, Vector3(10, 10, 10))
	check(shadows.at(8, 0) > 0.9, "under the ridge's shadow")
	check(shadows.at(13, 0) < 0.1, "shorter than a box's would be")
	done()
