class_name World
extends Node3D
## The view outside. Shows where the airplane is and holds no rules.
##
## Godot's world is x east, y up, z south, so a simulation point (north, east,
## down) becomes (east, -down, -north).

const FEET := 3.28084
const EYE := Vector3(0.0, -0.25, -0.8)  ## from the center of mass, in body meters
const LOOKS: Dictionary[String, float] = {"forward": 0.0, "left": 90.0, "right": -90.0, "behind": 180.0}
const GLANCE_DOWN := 3.0  ## degrees the head tips, to keep the runway in view
const MARKER_GAP := 60.0  ## the most between two edge markers, in meters
const MARKER_OUT := 1.5  ## from the pavement to a marker
const MARKER_SIZE := Vector3(0.4, 0.9, 0.4)
const SEGMENTS: Dictionary[String, String] = {"0": "abcdef", "2": "abged", "7": "abc", "9": "abcdfg"}

var camera := Camera3D.new()
var look_direction := "forward"

var _ground := MeshInstance3D.new()


static func to_view(point: Vector3) -> Vector3:
	return Vector3(point.y, -point.z, -point.x)


func _ready() -> void:
	var world := WorldData.load_world()
	_build_sky()
	_build_ground(world)
	_build_landmarks(world)
	_build_markers(world)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 90.0
	camera.near = 0.5
	camera.far = 40000.0
	add_child(camera)
	camera.current = true


## Where the markers stand along both runway edges, as (east, north).
static func marker_spots(world: Dictionary) -> Array[Vector2]:
	var length: float = world.runway.length_ft / FEET
	var out: float = world.runway.width_ft / FEET / 2.0 + MARKER_OUT
	var gaps := ceili(length / MARKER_GAP)
	var spots: Array[Vector2] = []
	for i in gaps + 1:
		for side: float in [-1.0, 1.0]:
			spots.append(Vector2(length * i / gaps, side * out))
	return spots


func follow(state: AirplaneState) -> void:
	var body := state.basis
	var eyes := Basis(to_view(body.y), to_view(-body.z), to_view(-body.x))
	var turned := Basis(Vector3.UP, deg_to_rad(LOOKS[look_direction]))
	var tipped := Basis(Vector3.RIGHT, deg_to_rad(-GLANCE_DOWN))
	camera.global_transform = Transform3D(eyes * turned * tipped, to_view(state.position + body * EYE))
	# The ground travels with the viewer, so it never runs out.
	_ground.position = Vector3(camera.position.x, 0.0, camera.position.z)


func _build_sky() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Look.SKY.darkened(0.12)
	sky_material.sky_horizon_color = Look.SKY_LOW
	sky_material.ground_horizon_color = Look.SKY_LOW
	sky_material.ground_bottom_color = Look.GRASS.darkened(0.3)
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.55
	var holder := WorldEnvironment.new()
	holder.environment = environment
	add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 0.75
	add_child(sun)


func _build_ground(world: Dictionary) -> void:
	var marks_and_areas := _flat_shapes(world)
	var material := ShaderMaterial.new()
	material.shader = load("res://src/ui/world/ground.gdshader")
	var lake: Dictionary = world.landmarks.lake
	var runway_length: float = world.runway.length_ft / FEET
	var half_width: float = world.runway.width_ft / FEET / 2.0
	for entry: Array in [["areas", marks_and_areas.areas], ["area_colors", marks_and_areas.colors],
			["area_count", marks_and_areas.areas.size()], ["marks", marks_and_areas.marks],
			["mark_count", marks_and_areas.marks.size()], ["lake", Vector3(lake.east_m, lake.north_m, lake.radius_m)],
			["runway", Vector2(runway_length, half_width)], ["grass", Look.GRASS],
			["water", Color("#4f93b8")], ["paint", Look.CREAM]]:
		material.set_shader_parameter(entry[0], entry[1])
	var plane := PlaneMesh.new()
	plane.size = Vector2(60000.0, 60000.0)
	plane.subdivide_width = 60
	plane.subdivide_depth = 60
	_ground.mesh = plane
	_ground.material_override = material
	add_child(_ground)


## Rectangles as (east, north, half east, half north), in the order they're painted.
func _flat_shapes(world: Dictionary) -> Dictionary:
	var areas: Array[Vector4] = []
	var colors: Array[Color] = []
	var paint := func(color: Color, east: float, north: float, length: float, width: float) -> void:
		areas.append(Vector4(east, north, length / 2.0, width / 2.0))
		colors.append(color)
	var length: float = world.runway.length_ft / FEET
	var width: float = world.runway.width_ft / FEET
	var end: float = world.grounds.end_ft / FEET
	var side: float = world.grounds.side_ft / FEET
	paint.call(Look.GRASS.lightened(0.12), length / 2.0, 0.0, length + 2.0 * end, width + 2.0 * side)
	var crops: Array[Color] = [Color("#c9b45c"), Color("#9c8449"), Color("#a9bd5a")]
	for i in world.fields.size():
		var field: Dictionary = world.fields[i]
		paint.call(crops[i % crops.size()], field.east_m, field.north_m, field.length_m, field.width_m)
	var road: Dictionary = world.landmarks.road
	paint.call(Color("#55575a"), road.east_m, 0.0, road.width_m, 20000.0)
	var pad: Dictionary = world.pad
	paint.call(Color("#8d908a"), pad.east_m, pad.north_m, 50.0, 40.0)
	paint.call(Color("#8d908a"), pad.east_m, pad.north_m / 2.0, 12.0, -pad.north_m)
	paint.call(Color("#55584f"), length / 2.0, 0.0, length, width)

	var marks: Array[Vector4] = []
	for edge: float in [-1.0, 1.0]:
		marks.append(Vector4(length / 2.0, edge * (width / 2.0 - 0.8), length / 2.0, 0.35))
	for threshold: float in [0.0, length]:
		var inward := 1.0 if threshold == 0.0 else -1.0
		for stripe: float in [-11.0, -8.0, -5.0, -2.0, 2.0, 5.0, 8.0, 11.0]:
			marks.append(Vector4(threshold + inward * 20.0, stripe, 12.0, 0.8))
	marks.append_array(_number("09", 55.0, 1.0))
	marks.append_array(_number("27", length - 55.0, -1.0))
	return {"areas": areas, "colors": colors, "marks": marks}


## Block digits read by a pilot landing toward `heading` (1 is east, -1 is west).
func _number(text: String, east: float, heading: float) -> Array[Vector4]:
	const TALL := 18.0
	const WIDE := 6.0
	const THICK := 1.4
	# Each segment as (across, up, half across, half up) in the digit's own frame.
	var shapes: Dictionary[String, Vector4] = {
		"a": Vector4(0.0, TALL / 2.0, WIDE / 2.0, THICK / 2.0),
		"b": Vector4(WIDE / 2.0, TALL / 4.0, THICK / 2.0, TALL / 4.0),
		"c": Vector4(WIDE / 2.0, -TALL / 4.0, THICK / 2.0, TALL / 4.0),
		"d": Vector4(0.0, -TALL / 2.0, WIDE / 2.0, THICK / 2.0),
		"e": Vector4(-WIDE / 2.0, -TALL / 4.0, THICK / 2.0, TALL / 4.0),
		"f": Vector4(-WIDE / 2.0, TALL / 4.0, THICK / 2.0, TALL / 4.0),
		"g": Vector4(0.0, 0.0, WIDE / 2.0, THICK / 2.0),
	}
	var marks: Array[Vector4] = []
	for i in text.length():
		var offset := (i - (text.length() - 1) / 2.0) * (WIDE + 4.0)
		for letter in SEGMENTS[text[i]]:
			var shape := shapes[letter]
			# Up is away from the threshold; across is to the pilot's right.
			marks.append(Vector4(east + heading * shape.y, -heading * (offset + shape.x), shape.w, shape.z))
	return marks


func _build_landmarks(world: Dictionary) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1981
	var landmarks: Dictionary = world.landmarks
	var town: Dictionary = landmarks.town
	var walls: Array[Color] = [Look.CREAM, Color("#c8a98a"), Color("#a9b4bd"), Color("#d8c27a")]
	for row in 5:
		for column in 5:
			if random.randf() < 0.2:
				continue
			var spot: Vector2 = Vector2(town.east_m, town.north_m) + Vector2(column - 2, row - 2) * town.size_m / 5.0 \
					+ Vector2(random.randf_range(-20, 20), random.randf_range(-20, 20))
			var size := Vector3(random.randf_range(18, 40), random.randf_range(8, 16), random.randf_range(18, 40))
			_box(spot, size, walls[random.randi() % walls.size()])
			_box(spot, Vector3(size.x + 2, 2.5, size.z + 2), Look.RED.darkened(0.15), size.y)
	var pad: Dictionary = world.pad
	var hangar := Vector2(pad.east_m - 5.0, pad.north_m - 60.0)  # out of the forward view
	_box(hangar, Vector3(30, 9, 22), Color("#a9b4bd"))
	_box(hangar, Vector3(32, 1.5, 24), Look.RED, 9.0)
	var tower: Dictionary = landmarks.water_tower
	var base := Vector2(tower.east_m, tower.north_m)
	for leg: Vector2 in [Vector2(-5, -5), Vector2(5, -5), Vector2(-5, 5), Vector2(5, 5)]:
		_box(base + leg, Vector3(1.2, tower.height_m, 1.2), Look.CREAM.darkened(0.2))
	var tank := SphereMesh.new()
	tank.radius = 9.0
	tank.height = 14.0
	_place(tank, base, tower.height_m - 1.0, Look.CREAM)
	# Clumps of trees: something with a known height, to judge a landing by.
	var pine := CylinderMesh.new()
	pine.top_radius = 0.0
	pine.bottom_radius = 4.0
	pine.height = 11.0
	pine.radial_segments = 6
	var clumps: Array[Vector2] = [Vector2(-300, 340), Vector2(700, 480), Vector2(1300, -420), Vector2(2400, 300),
			Vector2(-1100, -500), Vector2(300, -900), Vector2(-1900, 900), Vector2(1800, 1100)]
	for clump in clumps:
		for i in 14:
			_place(pine, clump + Vector2(random.randf_range(-70, 70), random.randf_range(-50, 50)),
					0.0, Color("#3f6b3a"))


## Low posts along the runway: something close and of one size, to judge the height
## of a landing by.
func _build_markers(world: Dictionary) -> void:
	var post := BoxMesh.new()
	post.size = MARKER_SIZE
	var material := StandardMaterial3D.new()
	material.albedo_color = Look.CREAM
	material.roughness = 1.0
	post.material = material
	var spots := marker_spots(world)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = post
	many.instance_count = spots.size()
	for i in spots.size():
		var at := Vector3(spots[i].x, MARKER_SIZE.y / 2.0, -spots[i].y)
		many.set_instance_transform(i, Transform3D(Basis(), at))
	var drawn := MultiMeshInstance3D.new()
	drawn.name = "RunwayMarkers"
	drawn.multimesh = many
	add_child(drawn)


## A box standing on the ground (or on `base` meters). spot is (east, north).
func _box(spot: Vector2, size: Vector3, color: Color, base := 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	_place(box, spot, base, color)


func _place(mesh: PrimitiveMesh, spot: Vector2, base: float, color: Color) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	instance.material_override = material
	var height: float = mesh.get_aabb().size.y
	instance.position = Vector3(spot.x, base + height / 2.0, -spot.y)
	add_child(instance)
